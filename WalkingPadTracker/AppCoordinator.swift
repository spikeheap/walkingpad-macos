import Combine

@MainActor
final class AppCoordinator: ObservableObject {
    /// Bumped to request the dashboard window be opened/raised. An always-present
    /// view (the menu-bar label) observes this and calls openWindow.
    @Published var openDashboardSignal = 0

    func requestOpenDashboard() { openDashboardSignal += 1 }
}
