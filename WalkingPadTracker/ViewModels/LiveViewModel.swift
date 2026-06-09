import Combine
import Foundation
import WalkingPadKit

@MainActor
final class LiveViewModel: ObservableObject {
    @Published var latest: BeltStatus?
    @Published var isConnected = false

    let controller: WalkingPadController
    private let store: SessionStore
    private var recorder = SessionRecorder(idleTimeout: 30)
    private var pumpTask: Task<Void, Never>?
    private var idleTickTask: Task<Void, Never>?

    init(controller: WalkingPadController, store: SessionStore) {
        self.controller = controller
        self.store = store
        pump()
        startIdleTicker()
    }

    private func pump() {
        pumpTask = Task { [weak self] in
            guard let self else { return }
            for await status in controller.statuses {
                self.latest = status
                self.isConnected = controller.isConnected
                if let done = self.recorder.ingest(status, at: Date()) { self.record(done) }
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
    }

    func backfillOnConnect() async {
        guard let record = await controller.requestLastRecord() else { return }
        let recent = store.mostRecent()
        let now = Date()
        if let session = SessionRecorder.backfillSession(from: record, recent: recent, now: now) {
            store.insert(session)
        }
    }

    func start() { controller.start() }
    func stop() { controller.stop() }
    func nudgeSpeed(_ delta: Double) {
        let base = latest?.speedKmh ?? 1.0
        // Snap to the nearest 0.5 km/h so the +/- buttons step predictably.
        let target = ((base + delta) / 0.5).rounded() * 0.5
        controller.setSpeed(kmh: target)
    }
}
