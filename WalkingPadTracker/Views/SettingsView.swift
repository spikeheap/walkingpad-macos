import SwiftUI
import WalkingPadKit

struct SettingsView: View {
    let store: SessionStore
    @AppStorage("dailyGoalSteps") private var goalSteps = 8000
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true
    @AppStorage("launchAtLogin") private var launchAtLogin = false

    var body: some View {
        Form {
            Section("Goal") {
                Stepper(
                    "Daily goal: \(goalSteps) steps", value: $goalSteps,
                    in: 1000...30000, step: 500)
            }
            Section("Notifications") {
                Toggle("Enable notifications", isOn: $notificationsEnabled)
            }
            Section("System") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, isOn in LaunchAtLogin.set(isOn) }
            }
            Section("Export") {
                Button("Export CSV…") { exportCSV() }
                Button("Export JSON…") { exportJSON() }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func exportCSV() {
        let csv = ExportService.csv(store.allSessions())
        ExportService.save(text: csv, suggestedName: "walkingpad.csv")
    }

    private func exportJSON() {
        let data = ExportService.json(store.allSessions())
        let text = String(data: data, encoding: .utf8) ?? ""
        ExportService.save(text: text, suggestedName: "walkingpad.json")
    }
}
