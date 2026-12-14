import SwiftUI
import AppKit
import NetWorthCore

// The starting point of the app. `@main` tells macOS to run this first.
// This is also where the pieces are connected (dependency injection):
// the store gets a repository, and the screens get the store.
@main
struct NetWorthApp: App {
    /// Saves to ~/Library/Application Support/NetWorthTracker/portfolio.json
    private static let repository = FilePortfolioRepository(fileURL: dataFileURL)

    private static var dataFileURL: URL {
        #if DEBUG
        // For trying the app without touching your real data:
        // NETWORTH_DATA_FILE=/tmp/test.json swift run
        if let path = ProcessInfo.processInfo.environment["NETWORTH_DATA_FILE"] {
            return URL(fileURLWithPath: path)
        }
        #endif
        return FilePortfolioRepository.applicationSupportFile()
    }

    /// Where stock search and prices come from. Swap this line to change source.
    private static let marketData: any MarketDataProvider = YahooMarketDataProvider()

    @StateObject private var store = PortfolioStore(
        repository: NetWorthApp.repository,
        marketData: NetWorthApp.marketData
    )

    var body: some Scene {
        WindowGroup("Net Worth") {
            RootView()
                .environmentObject(store)
                .environment(\.marketData, Self.marketData)
                .frame(minWidth: 900, minHeight: 560)
        }
        .defaultSize(width: 1150, height: 720)
        .commands {
            // ⌘N adds an expense (on the Spending screen) instead of
            // opening a second window, which this app doesn't need.
            CommandGroup(replacing: .newItem) {
                AddExpenseCommand()
            }
            CommandGroup(after: .newItem) {
                Divider()
                Button("Refresh Prices") {
                    Task { await store.refreshPrices() }
                }
                .keyboardShortcut("r", modifiers: .command)
                Button("Show Data File in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([Self.repository.fileURL])
                }
            }
        }

        Settings {
            SettingsView()
                .environmentObject(store)
        }
    }
}
