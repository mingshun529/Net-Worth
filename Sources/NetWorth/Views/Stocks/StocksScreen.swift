import SwiftUI
import NetWorthCore

/// The Stocks section: the list, and a stock's page pushed on top of it
/// (with a back button) when you open one.
struct StocksScreen: View {
    /// Kept by the window, so the Overview can open a stock's page directly.
    @Binding var path: [UUID]

    var body: some View {
        NavigationStack(path: $path) {
            StockListView(onOpen: { path.append($0) })
                .navigationDestination(for: UUID.self) { stockID in
                    StockDetailView(stockID: stockID)
                }
        }
    }
}
