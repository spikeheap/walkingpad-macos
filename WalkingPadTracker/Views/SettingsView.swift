import KeyboardShortcuts
import SwiftUI
import WalkingPadKit

struct SettingsView: View {
    let store: SessionStore
    @AppStorage("dailyGoalSteps") private var goalSteps = 8000
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @AppStorage("maintenanceMaxHours") private var maxHours = 30.0
    @AppStorage("maintenanceMaxDays") private var maxDays = 90
    @AppStorage("menuBarShowRing") private var menuBarShowRing = true
    @AppStorage("menuBarShowSteps") private var menuBarShowSteps = false
    @AppStorage("sitReminderEnabled") private var sitReminderEnabled = false
    @AppStorage("walkReminderEnabled") private var walkReminderEnabled = false
    @AppStorage("sitReminderMinutes") private var sitReminderMinutes = 30
    @AppStorage("walkReminderMinutes") private var walkReminderMinutes = 45

    private var maintenance: MaintenanceStatus { MaintenanceTracker.status(store: store) }

    var body: some View {
        Form {
            Section("Keyboard shortcuts") {
                KeyboardShortcuts.Recorder("Start walking", name: .startWalking)
                KeyboardShortcuts.Recorder("Stop walking", name: .stopWalking)
                KeyboardShortcuts.Recorder("Show dashboard", name: .showDashboard)
            }
            Section("Goal") {
                Stepper(
                    "Daily goal: \(goalSteps) steps", value: $goalSteps,
                    in: 1000...30000, step: 500)
            }
            Section("Menu bar") {
                Toggle("Show goal progress ring", isOn: $menuBarShowRing)
                Toggle("Show today's step count", isOn: $menuBarShowSteps)
            }
            Section("Reminders") {
                Toggle("Remind me to walk after sitting", isOn: $sitReminderEnabled)
                Stepper(
                    "After \(sitReminderMinutes) min sitting", value: $sitReminderMinutes,
                    in: 5...180, step: 5)
                Toggle("Remind me to rest while walking", isOn: $walkReminderEnabled)
                Stepper(
                    "After \(walkReminderMinutes) min walking", value: $walkReminderMinutes,
                    in: 5...180, step: 5)
            }
            Section("Notifications") {
                Toggle("Enable notifications", isOn: $notificationsEnabled)
            }
            Section("Belt maintenance") {
                LabeledContent("Run time since service") {
                    Text(
                        "\(maintenance.usedHours.formatted(.number.precision(.fractionLength(1)))) / \(Int(maxHours)) h"
                    )
                    .foregroundStyle(maintenance.hoursDue ? .orange : .primary)
                }
                LabeledContent("Days since service") {
                    Text("\(maintenance.daysSinceService) / \(maxDays)")
                        .foregroundStyle(maintenance.daysDue ? .orange : .primary)
                }
                if maintenance.isDue {
                    Label(
                        "Service due — lubricate the belt",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(.orange)
                }
                Stepper(value: $maxHours, in: 5...100, step: 5) {
                    Text("Service every \(Int(maxHours)) h (recommended: 30)")
                }
                Stepper(value: $maxDays, in: 7...365, step: 7) {
                    Text("…or every \(maxDays) days (recommended: 90)")
                }
                Button("Mark as serviced") { MaintenanceTracker.markServiced() }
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
