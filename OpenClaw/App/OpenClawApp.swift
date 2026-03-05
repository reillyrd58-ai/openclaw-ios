import SwiftUI

@main
struct OpenClawApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var appViewModel = AppViewModel()
    @State private var subscriptionManager = SubscriptionManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appViewModel)
                .environment(subscriptionManager)
                .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await appViewModel.onSceneActive() }
            case .background:
                // Gateway will auto-reconnect on next active; nothing to do
                break
            case .inactive:
                break
            @unknown default:
                break
            }
        }
    }
}
