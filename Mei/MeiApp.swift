import SwiftUI

@main
struct MeiApp: App {
    @State private var healthKit = HealthKitService()
    @State private var settings  = SettingsViewModel()
    @State private var chat      = ChatViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(healthKit)
                .environment(settings)
                .environment(chat)
        }
    }
}
