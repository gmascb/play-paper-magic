import SwiftUI

@main
struct PlayPaperMagicApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .accentColor(Theme.amber)
                .preferredColorScheme(.dark)
        }
    }
}
