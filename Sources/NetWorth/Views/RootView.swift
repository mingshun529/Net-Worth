import SwiftUI
import NetWorthCore

/// The screens the sidebar can open.
enum SidebarDestination: Hashable {
    case overview
    case performance
    case list(ItemKind)
    case spending
}

/// The main window: sidebar on the left, the selected screen on the right.
struct RootView: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var destination: SidebarDestination? = .overview
    /// The stock pages open on top of the Stocks list (empty = the list).
    @State private var stockPath: [UUID] = []

    /// How old prices can get before they're refreshed automatically.
    private static let priceMaxAge: TimeInterval = 15 * 60

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $destination)
        } detail: {
            switch destination ?? .overview {
            case .overview:
                OverviewView(open: { destination = $0 }, openStock: openStock)
            case .performance:
                PerformanceView()
            case .list(.stock):
                StocksScreen(path: $stockPath)
            case .list(.bond):
                BondListView()
            case .list(.cash):
                CashListView()
            case .list(.debt):
                DebtListView()
            case .spending:
                SpendingScreen()
            }
        }
        // Leaving Stocks from the sidebar goes back to the list next time.
        .onChange(of: destination) { _, new in
            if new != .list(.stock) { stockPath = [] }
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
                // SGD → MYR rates for your spending (only if you've logged any).
                await store.refreshExchangeRatesIfNeeded(maxAge: Self.priceMaxAge)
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

    /// Shows the Stocks section with this stock's page open.
    private func openStock(_ id: UUID) {
        destination = .list(.stock)
        stockPath = [id]
    }
}
