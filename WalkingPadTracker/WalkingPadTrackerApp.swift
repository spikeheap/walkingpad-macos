import SwiftUI
import WalkingPadKit

@main
struct WalkingPadTrackerApp: App {
    var body: some Scene {
        MenuBarExtra("WalkingPad", systemImage: "figure.walk") {
            Text("WalkingPad Tracker \(WalkingPadKit.version)")
            Divider()
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
        .menuBarExtraStyle(.window)
    }
}
