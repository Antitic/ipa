import SwiftUI

@main
struct PaperclipApp: App {
    @StateObject private var store = Store()
    @StateObject private var updater = Updater()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(updater)
                .preferredColorScheme(.dark)
                .tint(.clip)
                .task {
                    await store.start()
                    await updater.check(auto: true)
                }
                .onChange(of: phase) { _, new in
                    if new == .active { Task { await updater.check(auto: true) } }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var updater: Updater
    @State private var tab = UserDefaults.standard.integer(forKey: "tab")

    var body: some View {
        if store.connected || store.demo {
            TabView(selection: $tab) {
                HomeView()
                    .tabItem { Label("Accueil", systemImage: "house.fill") }
                    .tag(0)
                    .badge(store.pendingApprovals.count)
                AgentsView()
                    .tabItem { Label("Agents", systemImage: "person.2.fill") }
                    .tag(1)
                TasksView()
                    .tabItem { Label("Tâches", systemImage: "checkmark.square.fill") }
                    .tag(2)
                SettingsView()
                    .tabItem { Label("Réglages", systemImage: "slider.horizontal.3") }
                    .tag(3)
                    .badge(updater.available ? 1 : 0)
            }
        } else {
            ConnectView()
        }
    }
}
