import SwiftUI

struct MainWindow: View {
    @ObservedObject var live: LiveViewModel
    let store: SessionStore

    var body: some View {
        TabView {
            TodayView(live: live, store: store)
                .tabItem { Label("Today", systemImage: "sun.max") }
            HistoryView()
                .tabItem { Label("History", systemImage: "list.bullet") }
            TrendsView(store: store)
                .tabItem { Label("Trends", systemImage: "chart.bar") }
            SettingsView(store: store)
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .padding()
        .frame(minWidth: 640, minHeight: 420)
    }
}
