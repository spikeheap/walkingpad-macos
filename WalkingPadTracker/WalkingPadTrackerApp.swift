import SwiftUI
import WalkingPadKit

@main
struct WalkingPadTrackerApp: App {
    @StateObject private var live: LiveViewModel
    private let store: SessionStore

    init() {
        let store = SessionStore()
        self.store = store
        _live = StateObject(
            wrappedValue: LiveViewModel(controller: WalkingPadController(), store: store))
    }

    var body: some Scene {
        MenuBarExtra("WalkingPad", systemImage: "figure.walk") {
            VStack(alignment: .leading, spacing: 6) {
                Text(live.isConnected ? "Connected" : "Searching…")
                    .foregroundStyle(.secondary)
                if let status = live.latest {
                    Text("\(status.steps) steps")
                }
                HStack {
                    Button("Start") { live.start() }
                    Button("Stop") { live.stop() }
                }
                Divider()
                Button("Quit") { NSApplication.shared.terminate(nil) }
            }
            .padding(12)
            .frame(width: 200)
        }
        .menuBarExtraStyle(.window)
        .onChange(of: live.isConnected) { _, connected in
            if connected { Task { await live.backfillOnConnect() } }
        }
    }
}
