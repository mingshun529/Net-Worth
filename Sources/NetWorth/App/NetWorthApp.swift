import SwiftUI
import NetWorthCore

// The starting point of the app. `@main` tells macOS to run this first.
// This is also where the pieces are connected (dependency injection):
// the store gets a repository, and the screens get the store.
@main
struct NetWorthApp: App {
    // Step 2: data lives in memory only.
    // Step 3 swaps this one line for a repository that saves to a file.
    @StateObject private var store = PortfolioStore(repository: InMemoryPortfolioRepository())

    var body: some Scene {
        WindowGroup("Net Worth") {
            RootView()
                .environmentObject(store)
                .frame(minWidth: 900, minHeight: 560)
        }
        .defaultSize(width: 1150, height: 720)
    }
}
