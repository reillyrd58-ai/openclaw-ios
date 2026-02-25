import SwiftUI

@main
struct OpenClawApp: App {
    @State private var appViewModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appViewModel)
                .preferredColorScheme(.dark)
        }
    }
}
