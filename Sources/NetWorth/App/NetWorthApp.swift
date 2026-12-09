import SwiftUI
import AppKit
import NetWorthCore

// The starting point of the app. `@main` tells macOS to run this first.
// This is also where the pieces are connected (dependency injection):
// the store gets a repository, and the screens get the store.
@main
struct NetWorthApp: App {
    /// Saves to ~/Library/Application Support/NetWorthTracker/portfolio.json
    private static let repository = FilePortfolioRepository(
        fileURL: FilePortfolioRepository.applicationSupportFile()
    )

    /// Where stock search and prices come from. Swap this line to change source.
    private static let marketData: any MarketDataProvider = YahooMarketDataProvider()

    @StateObject private var store = PortfolioStore(repository: NetWorthApp.repository)

    var body: some Scene {
        WindowGroup("Net Worth") {
            RootView()
                .environmentObject(store)
                .environment(\.marketData, Self.marketData)
                .frame(minWidth: 900, minHeight: 560)
        }
        .defaultSize(width: 1150, height: 720)
        .commands {
            CommandGroup(after: .newItem) {
                Divider()
                Button("Show Data File in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([Self.repository.fileURL])
                }
            }
        }
    }
}
