import SwiftUI
import NetWorthCore

/// The home screen: summary cards, where your money is, stock P&L,
/// interest, and your largest holdings.
///
/// This view only arranges the panels. Each panel is its own small view
/// in this folder and gets the data it needs passed in.
struct OverviewView: View {
    @EnvironmentObject private var store: PortfolioStore
    /// Lets the overview jump to a list screen in the sidebar.
    let open: (SidebarDestination) -> Void
    /// Opens one stock's page.
    let openStock: (UUID) -> Void

    private var portfolio: Portfolio { store.portfolio }

    var body: some View {
        Group {
            if portfolio.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        SummaryCards(
                            portfolio: portfolio,
                            change: store.history.change(to: portfolio.netWorth, overDays: 30, from: .now)
                        )
                        if store.stockHistory.count > 1 {
                            ReturnTrendPanel(points: store.stockHistory, benchmarks: store.shownBenchmarkLines,
                                             onOpen: { open(.performance) })
                        }
                        AllocationPanel(slices: portfolio.allocation)
                        HStack(alignment: .top, spacing: 16) {
                            StockPnLPanel(portfolio: portfolio, onOpenStocks: { open(.list(.stock)) })
                            VStack(spacing: 16) {
                                InterestPanel(portfolio: portfolio)
                                DividendsPanel(portfolio: portfolio, upcoming: store.upcomingDividends)
                            }
                        }
                        if !portfolio.openStocks.isEmpty {
                            TopHoldingsPanel(portfolio: portfolio, onSeeAll: { open(.list(.stock)) }, onOpenStock: openStock)
                        }
                        historyNote
                    }
                    .padding(24)
                }
            }
        }
        .navigationTitle("Overview")
    }

    /// Shows that daily history is being collected for the charts (Step 7).
    @ViewBuilder private var historyNote: some View {
        if let first = store.history.first {
            let days = store.history.snapshots.count
            Label(
                "\(days) day\(days == 1 ? "" : "s") of history saved since \(first.date.formatted(date: .abbreviated, time: .omitted))",
                systemImage: "clock.arrow.circlepath"
            )
            .font(.callout)
            .foregroundStyle(.secondary)
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Start tracking your net worth", systemImage: "chart.pie")
        } description: {
            Text("Add what you own and what you owe. Pick where to start:")
        } actions: {
            HStack {
                ForEach(ItemKind.allCases) { kind in
                    Button {
                        open(.list(kind))
                    } label: {
                        Label(kind.title, systemImage: kind.iconName)
                    }
                }
            }
        }
    }
}
