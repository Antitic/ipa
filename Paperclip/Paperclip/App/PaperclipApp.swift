import SwiftUI
import UIKit

@main
struct PaperclipApp: App {
    @StateObject private var store = Store()
    @StateObject private var updater = Updater()
    @Environment(\.scenePhase) private var phase

    init() { Appearance.apply() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(updater)
                .preferredColorScheme(.dark)
                .tint(.pcFg)
                .task {
                    await store.start()
                    await updater.check(auto: true)
                }
                .onChange(of: phase) { _, new in
                    if new == .active {
                        Task {
                            await store.refresh()
                            await updater.check(auto: true)
                        }
                    }
                }
        }
    }
}

enum Appearance {
    static func apply() {
        let titleFont = UIFont(name: "PCInter-SemiBold", size: 16) ?? .systemFont(ofSize: 16, weight: .semibold)
        let largeFont = UIFont(name: "PCInter-Bold", size: 32) ?? .systemFont(ofSize: 32, weight: .bold)
        if #available(iOS 26.0, *) {
            // Barres en Liquid Glass natif : on ne touche qu'aux polices.
            UINavigationBar.appearance().titleTextAttributes = [.foregroundColor: UIColor(Color.pcFg), .font: titleFont]
            UINavigationBar.appearance().largeTitleTextAttributes = [.foregroundColor: UIColor(Color.pcFg), .font: largeFont]
            UITextField.appearance().tintColor = UIColor(Color.pcFg)
            return
        }
        let bg = UIColor(Color.pcBackground)
        let fg = UIColor(Color.pcFg)
        let border = UIColor(Color.pcBorder)

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = bg
        nav.shadowColor = border
        nav.titleTextAttributes = [.foregroundColor: fg, .font: UIFont(name: "PCInter-SemiBold", size: 16) ?? .systemFont(ofSize: 16, weight: .semibold)]
        nav.largeTitleTextAttributes = [.foregroundColor: fg, .font: UIFont(name: "PCInter-Bold", size: 30) ?? .systemFont(ofSize: 30, weight: .bold)]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor(Color.pcSidebar)
        tab.shadowColor = border
        let item = UITabBarItemAppearance()
        let font = UIFont(name: "PCInter-Medium", size: 10) ?? .systemFont(ofSize: 10, weight: .medium)
        item.normal.iconColor = UIColor(Color.pcDim)
        item.normal.titleTextAttributes = [.foregroundColor: UIColor(Color.pcDim), .font: font]
        item.selected.iconColor = fg
        item.selected.titleTextAttributes = [.foregroundColor: fg, .font: font]
        item.normal.badgeBackgroundColor = UIColor(Color.ask)
        tab.stackedLayoutAppearance = item
        tab.inlineLayoutAppearance = item
        tab.compactInlineLayoutAppearance = item
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        UITableView.appearance().backgroundColor = bg
        UITextField.appearance().tintColor = fg
        UITextView.appearance().tintColor = fg
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var updater: Updater
    @State private var tab = UserDefaults.standard.integer(forKey: "tab")

    var body: some View {
        Group {
            if store.connected || store.demo {
                TabView(selection: $tab) {
                    HomeView()
                        .tabItem { Label("Accueil", systemImage: "tray") }
                        .tag(0)
                        .badge(store.pendingApprovals.count)
                    ChatsView()
                        .tabItem { Label("Chats", systemImage: "bubble.left.and.bubble.right") }
                        .tag(1)
                    TasksView()
                        .tabItem { Label("Tâches", systemImage: "circle.dashed") }
                        .tag(2)
                    AgentsView()
                        .tabItem { Label("Agents", systemImage: "person.2") }
                        .tag(3)
                    SettingsView()
                        .tabItem { Label("Réglages", systemImage: "gearshape") }
                        .tag(4)
                        .badge(updater.available ? 1 : 0)
                }
            } else {
                ConnectView()
            }
        }
        .background(Backdrop())
    }
}
