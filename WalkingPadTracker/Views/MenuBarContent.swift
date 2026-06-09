import AppKit
import SwiftUI
import WalkingPadKit

struct MenuBarContent: View {
    @ObservedObject var live: LiveViewModel
    let store: SessionStore
    @Environment(\.openWindow) private var openWindow
    @AppStorage("sitReminderEnabled") private var sitReminderEnabled = false
    @AppStorage("walkReminderEnabled") private var walkReminderEnabled = false

    // Prefer the in-progress session totals so the display survives the belt
    // zeroing its live counters on stop; fall back to the raw belt status.
    private var displaySteps: Int { live.pending?.steps ?? live.latest?.steps ?? 0 }
    private var displayDistanceKm: Double {
        live.pending?.distanceKm ?? live.latest?.distanceKm ?? 0
    }
    private var displayDurationSec: Int {
        live.pending?.durationSec ?? Int(live.latest?.elapsed ?? 0)
    }

    private var pendingTodaySteps: Int {
        guard let pending = live.pending, Calendar.current.isDateInToday(pending.start) else {
            return 0
        }
        return pending.steps
    }
    private var todaySteps: Int {
        let saved =
            store.totals(by: .day)
            .last(where: { Calendar.current.isDateInToday($0.bucketStart) })?.steps ?? 0
        return saved + pendingTodaySteps
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle().fill(live.isConnected ? .green : .secondary)
                    .frame(width: 8, height: 8)
                Text(live.isConnected ? "Connected" : "Searching…")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text("\(displaySteps) steps").font(.title2).bold().monospacedDigit()
            Text(subtitle).font(.caption).foregroundStyle(.secondary)
            Text("Today: \(todaySteps) steps").font(.caption)
            HStack {
                Button("Start") { live.start() }
                Button("Stop") { live.stop() }
                Spacer()
                Button("–") { live.nudgeSpeed(-0.5) }
                Button("+") { live.nudgeSpeed(0.5) }
            }
            Toggle("Remind me to walk", isOn: $sitReminderEnabled)
            Toggle("Remind me to rest", isOn: $walkReminderEnabled)
            Divider()
            Button("Open dashboard…") {
                openWindow(id: "main")
                // A menu-bar (LSUIElement) app doesn't foreground itself, so bring
                // the app forward or an already-open window stays buried.
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
        .padding(12).frame(width: 240)
    }

    private var subtitle: String {
        let distance = displayDistanceKm.formatted(.number.precision(.fractionLength(2)))
        let speed = (live.latest?.speedKmh ?? 0).formatted(.number.precision(.fractionLength(1)))
        return "\(distance) km · \(timeString(displayDurationSec)) · \(speed) km/h"
    }

    private func timeString(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let secs = seconds % 60
        return secs < 10 ? "\(minutes):0\(secs)" : "\(minutes):\(secs)"
    }
}
