import AppKit
import SwiftUI
import WalkingPadKit

struct MenuBarContent: View {
    @ObservedObject var live: LiveViewModel
    @Environment(\.openWindow) private var openWindow
    @AppStorage("sitReminderEnabled") private var sitReminderEnabled = false
    @AppStorage("walkReminderEnabled") private var walkReminderEnabled = false

    // The current walk's totals (the in-progress session), or zero when idle — not
    // the raw belt status, which can hold a stale total after the belt is powered off.
    private var displaySteps: Int { live.pending?.steps ?? 0 }
    private var displayDistanceKm: Double { live.pending?.distanceKm ?? 0 }
    private var displayDurationSec: Int { live.pending?.durationSec ?? 0 }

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
            Text("Today: \(live.todaySteps) steps").font(.caption)
            if let maintenance = live.maintenance, maintenance.isDue {
                serviceDueRow(maintenance)
            }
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

    private func serviceDueRow(_ maintenance: MaintenanceStatus) -> some View {
        let hours = maintenance.usedHours.formatted(.number.precision(.fractionLength(1)))
        return VStack(alignment: .leading, spacing: 4) {
            Label("Belt due for lubrication", systemImage: "wrench.fill")
                .foregroundStyle(.orange)
            Text("\(hours) h · \(maintenance.daysSinceService) days since service")
                .font(.caption).foregroundStyle(.secondary)
            Button("Mark as serviced") { live.markServiced() }
        }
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
