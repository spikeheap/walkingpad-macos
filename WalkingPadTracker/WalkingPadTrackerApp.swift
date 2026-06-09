import KeyboardShortcuts
import SwiftData
import SwiftUI
import WalkingPadKit

@main
struct WalkingPadTrackerApp: App {
    @StateObject private var live: LiveViewModel
    private let store: SessionStore
    private let coordinator = AppCoordinator()

    init() {
        // Register factory defaults so notifications, goal threshold, and reminders
        // are active on first launch, before the user ever opens Settings.
        UserDefaults.standard.register(defaults: [
            "notificationsEnabled": true,
            "dailyGoalSteps": 8000,
            "maintenanceMaxHours": 30.0,
            "maintenanceMaxDays": 90,
            "menuBarShowRing": true,
            "menuBarShowSteps": false,
            "sitReminderEnabled": false,
            "walkReminderEnabled": false,
            "sitReminderMinutes": 30,
            "walkReminderMinutes": 45,
        ])
        let store = SessionStore()
        self.store = store
        let vm = LiveViewModel(controller: WalkingPadController(), store: store)
        _live = StateObject(wrappedValue: vm)
        NotificationService.requestAuthorization()

        KeyboardShortcuts.onKeyUp(for: .startWalking) { vm.start() }
        KeyboardShortcuts.onKeyUp(for: .stopWalking) { vm.stop() }
        KeyboardShortcuts.onKeyUp(for: .showDashboard) { [coordinator] in
            coordinator.requestOpenDashboard()
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(live: live, store: store)
        } label: {
            MenuBarLabel(live: live, store: store, coordinator: coordinator)
        }
        .menuBarExtraStyle(.window)
        .onChange(of: live.isConnected) { _, connected in
            if connected { Task { await live.backfillOnConnect() } }
        }

        Window("WalkingPad", id: "main") {
            MainWindow(live: live, store: store)
                .modelContainer(store.container)
        }
        .defaultSize(width: 720, height: 480)
    }
}
