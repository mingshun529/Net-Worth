import SwiftUI
import NetWorthCore

/// The screens the sidebar can open.
enum SidebarDestination: Hashable {
    case overview
    case performance
    case list(ItemKind)
}

/// The main window: sidebar on the left, the selected screen on the right.
struct RootView: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var destination: SidebarDestination? = .overview

    /// How old prices can get before they're refreshed automatically.
    private static let priceMaxAge: TimeInterval = 15 * 60

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $destination)
        } detail: {
            switch destination ?? .overview {
            case .overview:
                OverviewView(open: { destination = $0 })
            case .performance:
                PerformanceView()
            case .list(.stock):
                StocksScreen()
            case .list(.bond):
                BondListView()
            case .list(.cash):
                CashListView()
            case .list(.debt):
                DebtListView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                PriceStatusView()
            }
        }
        // Keep prices fresh: refresh on launch if they're more than
        // 15 minutes old, then check again every 15 minutes while open.
        .task {
            while !Task.isCancelled {
                await store.refreshPricesIfStale(maxAge: Self.priceMaxAge)
                // Past prices for the charts: downloads only tickers not loaded yet.
                await store.loadStockHistory()
                try? await Task.sleep(for: .seconds(Self.priceMaxAge))
            }
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.errorMessage ?? "")
        }
    }
}
