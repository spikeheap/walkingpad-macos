import SwiftData
import SwiftUI
import WalkingPadKit

@main
struct WalkingPadTrackerApp: App {
    @StateObject private var live: LiveViewModel
    private let store: SessionStore

    init() {
        // Register factory defaults so notifications and the goal threshold are
        // active on first launch, before the user ever opens Settings.
        UserDefaults.standard.register(defaults: [
            "notificationsEnabled": true,
            "dailyGoalSteps": 8000,
            "maintenanceMaxHours": 30.0,
            "maintenanceMaxDays": 90,
            "menuBarShowRing": true,
            "menuBarShowSteps": false,
        ])
        let store = SessionStore()
        self.store = store
        _live = StateObject(
            wrappedValue: LiveViewModel(controller: WalkingPadController(), store: store))
        NotificationService.requestAuthorization()
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(live: live, store: store)
        } label: {
            MenuBarLabel(live: live, store: store)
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
