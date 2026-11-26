import AppKit
import Combine
import Foundation
import WalkingPadKit

@MainActor
final class LiveViewModel: NSObject, ObservableObject {
    @Published var latest: BeltStatus?
    @Published var isConnected = false
    /// The in-progress session's running totals (nil when no session is active).
    /// Used so the UI keeps showing the walk after the belt zeroes on stop.
    @Published var pending: ActiveTotals?
    /// Today's total steps (saved + in-progress), recomputed on a clock so it resets
    /// at midnight even with no belt activity.
    @Published var todaySteps: Int = 0
    /// Belt service status, refreshed on the clock and after each saved session so
    /// a due service shows in the menu bar.
    @Published var maintenance: MaintenanceStatus?

    let controller: WalkingPadController
    private let store: SessionStore
    private var recorder = SessionRecorder(idleTimeout: 30)
    private var pumpTask: Task<Void, Never>?
    private var idleTickTask: Task<Void, Never>?
    private var explicitStopTask: Task<Void, Never>?
    private var startTask: Task<Void, Never>?
    private var clockTask: Task<Void, Never>?
    private var savedTodaySteps = 0
    /// The direction of the last explicit start/stop and when it was issued. `latest`
    /// lags the belt by a poll, so `toggle()` trusts this within a short window.
    private var lastToggleIntent: (running: Bool, at: Date)?

    // Reminder state machine
    private var sittingSince: Date?
    private var walkingNotified = false
    private var sittingNotified = false

    init(controller: WalkingPadController, store: SessionStore) {
        self.controller = controller
        self.store = store
        super.init()
        refreshSavedToday()
        refreshMaintenance()
        pump()
        startIdleTicker()
        startClock()
        // Flush any pending session if the app is quit (menu Quit, ⌘Q, etc.).
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleTerminate),
            name: NSApplication.willTerminateNotification, object: nil)
        // Restart the "time to walk" clock when the user returns to the Mac.
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(handlePresence),
            name: NSWorkspace.didWakeNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(handlePresence),
            name: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil)
    }

    /// Re-read today's saved steps from the store (a SwiftData fetch) and recompute
    /// the published total. Called on save and on the clock (for the midnight reset).
    private func refreshSavedToday() {
        savedTodaySteps =
            store.totals(by: .day)
            .last(where: { Calendar.current.isDateInToday($0.bucketStart) })?.steps ?? 0
        recomputeToday()
    }

    /// Cheap recompute (no fetch) from the cached saved steps plus the in-progress
    /// session — call whenever `pending` changes.
    private func recomputeToday() {
        let pendingToday =
            pending.map { Calendar.current.isDateInToday($0.start) ? $0.steps : 0 } ?? 0
        let value = savedTodaySteps + pendingToday
        if todaySteps != value { todaySteps = value }
    }

    private func startClock() {
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                self?.refreshSavedToday()  // recompute (catches the midnight reset)
                self?.refreshMaintenance()  // picks up service-interval changes in Settings
            }
        }
    }

    @objc private func handlePresence() {
        // Login / wake / unlock: restart the sit clock from now so time away isn't
        // counted as sitting and we don't nag the instant the user sits down.
        guard !(latest?.isMoving ?? false) else { return }
        sittingSince = Date()
        sittingNotified = false
    }

    private func pump() {
        pumpTask = Task { [weak self] in
            guard let self else { return }
            for await status in controller.statuses {
                // Assign only on change so an idle belt doesn't re-render the UI
                // (and re-rasterise the menu-bar label) every poll.
                if self.latest != status { self.latest = status }
                if self.isConnected != controller.isConnected {
                    self.isConnected = controller.isConnected
                }
                if status.isMoving { self.explicitStopTask?.cancel() }
                if let done = self.recorder.ingest(status, at: Date()) { self.record(done) }
                let active = self.recorder.activeTotals
                if self.pending != active { self.pending = active }
                self.recomputeToday()
                self.updateReminders(
                    isMoving: status.isMoving,
                    walkingDurationSec: self.recorder.activeTotals?.durationSec ?? 0)
            }
        }
    }

    // The belt stops sending notifications while idle, so periodically re-feed the
    // last non-moving sample with a fresh timestamp to flush the idle timeout.
    private func startIdleTicker() {
        idleTickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard let self, let last = self.latest, !last.isMoving else { continue }
                if let done = self.recorder.ingest(last, at: Date()) { self.record(done) }
                let active = self.recorder.activeTotals
                if self.pending != active { self.pending = active }
                self.recomputeToday()
                self.updateReminders(isMoving: false, walkingDurationSec: 0)
            }
        }
    }

    private func updateReminders(isMoving: Bool, walkingDurationSec: Int) {
        let defaults = UserDefaults.standard
        if isMoving {
            sittingSince = nil
            sittingNotified = false
            let mins = defaults.integer(forKey: "walkReminderMinutes")
            let walkDue =
                defaults.bool(forKey: "walkReminderEnabled")
                && mins > 0 && walkingDurationSec >= mins * 60 && !walkingNotified
            if walkDue {
                NotificationService.notify(
                    title: "Time for a break",
                    body: "You've been walking for \(mins) minutes.")
                walkingNotified = true
            }
        } else {
            walkingNotified = false
            if sittingSince == nil { sittingSince = Date() }
            let mins = defaults.integer(forKey: "sitReminderMinutes")
            if let since = sittingSince {
                let sitDue =
                    defaults.bool(forKey: "sitReminderEnabled") && mins > 0
                    && Date().timeIntervalSince(since) >= Double(mins * 60) && !sittingNotified
                if sitDue {
                    NotificationService.notify(
                        title: "Time to move",
                        body: "You've been sitting for \(mins) minutes — start a walk?")
                    sittingNotified = true
                }
            }
        }
    }

    private func record(_ done: RecordedSession) {
        let goal = UserDefaults.standard.integer(forKey: "dailyGoalSteps")
        let before =
            store.totals(by: .day)
            .last(where: { Calendar.current.isDateInToday($0.bucketStart) })?.steps ?? 0
        store.insert(done)
        NotificationService.notify(title: "Session saved", body: "\(done.steps) steps recorded.")
        if goal > 0, before < goal, before + done.steps >= goal {
            NotificationService.notify(title: "Daily goal reached", body: "\(goal) steps today.")
        }
        MaintenanceTracker.notifyIfDue(store: store)
        refreshSavedToday()
        refreshMaintenance()
    }

    private func refreshMaintenance() {
        let value = MaintenanceTracker.status(store: store)
        if maintenance != value { maintenance = value }
    }

    func markServiced() {
        MaintenanceTracker.markServiced()
        refreshMaintenance()
    }

    /// Finalise any in-progress session immediately, bypassing the idle timeout.
    func flush() {
        if let done = recorder.flush() { record(done) }
        pending = recorder.activeTotals
        recomputeToday()
    }

    @objc private func handleTerminate() { flush() }

    func backfillOnConnect() async {
        guard let record = await controller.requestLastRecord() else { return }
        let now = Date()
        if let session = SessionRecorder.backfillSession(
            from: record, existing: store.recentSessions(), now: now)
        {
            store.insert(session)
            pending = recorder.activeTotals
            refreshSavedToday()
        }
    }

    /// Start if the belt is stopped, stop if it's running (single toggle shortcut).
    func toggle() {
        // `latest` lags the belt by up to a poll, so just after a command it still
        // reports the old direction: the post-stop deceleration ramp reads as moving,
        // and a pending start still reads as stopped. Within a short window after an
        // explicit command, trust that command's intent; otherwise use the live sample.
        let running: Bool
        if let intent = lastToggleIntent, Date().timeIntervalSince(intent.at) < 5 {
            running = intent.running
        } else {
            running = latest?.isMoving == true
        }
        if running { stop() } else { start() }
    }

    func start() {
        lastToggleIntent = (true, Date())
        // The belt won't start from standby until it's in manual mode, and control
        // frames are written without response — so the first command after an idle
        // link can be lost over the air (no beep, belt doesn't move). Resend only
        // while the belt is still in standby: once it's counting down (0 km/h) or
        // running, another start is heard as a second start or even a stop.
        startTask?.cancel()
        let baseline = latest?.state
        startTask = Task { [weak self] in
            for _ in 0..<4 {
                guard let self, !Task.isCancelled, !self.startAcknowledged(since: baseline)
                else { return }
                if self.latest?.mode != .manual {
                    self.controller.setMode(.manual)
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled, !self.startAcknowledged(since: baseline) else {
                        return
                    }
                }
                self.controller.start()
                // Idle polling is slow (2 s), so ask for a fresh status before
                // deciding whether the start landed.
                try? await Task.sleep(for: .milliseconds(2000))
                self.controller.requestStatus()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    /// The belt has taken the start: it reports a known starting/running state, or
    /// has left its pre-start state for anything but standby (state codes vary by
    /// firmware, e.g. some report the countdown as an unrecognised value).
    private func startAcknowledged(since baseline: BeltState?) -> Bool {
        guard let latest else { return false }
        if latest.isStartAcknowledged { return true }
        guard let baseline else { return false }
        return latest.state != baseline && latest.state != .standby
    }

    func stop() {
        lastToggleIntent = (false, Date())
        startTask?.cancel()  // abandon any in-flight start retries
        controller.stop()
        // An explicit stop is a definite end: finalise after a short grace, unless
        // the belt starts moving again first (pump cancels this task on movement).
        explicitStopTask?.cancel()
        explicitStopTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard let self, !Task.isCancelled else { return }
            if !(self.latest?.isMoving ?? false) { self.flush() }
        }
    }

    func nudgeSpeed(_ delta: Double) {
        let base = latest?.speedKmh ?? 1.0
        // Snap to the nearest 0.5 km/h so the +/- buttons step predictably.
        let target = ((base + delta) / 0.5).rounded() * 0.5
        controller.setSpeed(kmh: target)
    }
}
