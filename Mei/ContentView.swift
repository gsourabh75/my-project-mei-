import SwiftUI

struct ContentView: View {
    @Environment(HealthKitService.self) private var healthKit
    @Environment(SettingsViewModel.self) private var settings
    @Environment(ChatViewModel.self) private var chat

    var body: some View {
        TabView {
            ChatView()
                .tabItem { Label("Coach", systemImage: "bubble.left.and.bubble.right.fill") }
            DashboardView()
                .tabItem { Label("Health", systemImage: "heart.fill") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        .tint(.teal)
        .task {
            await healthKit.requestAuthorization()
        }
    }
}
