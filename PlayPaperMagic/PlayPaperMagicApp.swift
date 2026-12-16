import SwiftUI

@main
struct PlayPaperMagicApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .accentColor(Theme.amber)
                .preferredColorScheme(.dark)
        }
    }
}
