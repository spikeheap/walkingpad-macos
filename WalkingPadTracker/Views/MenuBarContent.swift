import SwiftUI
import WalkingPadKit

struct MenuBarContent: View {
    @ObservedObject var live: LiveViewModel
    let store: SessionStore
    @Environment(\.openWindow) private var openWindow

    private var todaySteps: Int {
        store.totals(by: .day)
            .last(where: { Calendar.current.isDateInToday($0.bucketStart) })?.steps ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle().fill(live.isConnected ? .green : .secondary)
                    .frame(width: 8, height: 8)
                Text(live.isConnected ? "Connected" : "Searching…")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let status = live.latest {
                Text("\(status.steps) steps").font(.title2).bold()
                Text(subtitle(for: status)).font(.caption).foregroundStyle(.secondary)
            }
            Text("Today: \(todaySteps) steps").font(.caption)
            HStack {
                Button("Start") { live.start() }
                Button("Stop") { live.stop() }
                Spacer()
                Button("–") { live.nudgeSpeed(-0.5) }
                Button("+") { live.nudgeSpeed(0.5) }
            }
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

    private func subtitle(for status: BeltStatus) -> String {
        let time = timeString(status.elapsed)
        return String(
            format: "%.1f km · %@ · %.1f km/h",
            status.distanceKm, time, status.speedKmh)
    }

    private func timeString(_ interval: TimeInterval) -> String {
        let minutes = Int(interval) / 60
        let seconds = Int(interval) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
