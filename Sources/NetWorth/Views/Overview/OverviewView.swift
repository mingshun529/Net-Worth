import SwiftUI
import NetWorthCore

/// A simple summary for now: net worth, assets, debts and stock P&L.
/// Step 4 expands this screen with more detail and charts.
struct OverviewView: View {
    @EnvironmentObject private var store: PortfolioStore
    /// Lets the overview jump to a list screen in the sidebar.
    let open: (SidebarDestination) -> Void

    private var portfolio: Portfolio { store.portfolio }

    var body: some View {
        Group {
            if portfolio.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 16) {
                            StatCard(title: "Net worth", value: portfolio.netWorth.compactCurrency)
                            StatCard(title: "Assets", value: portfolio.totalAssets.compactCurrency)
                            StatCard(title: "Debts", value: portfolio.totalDebts.compactCurrency)
                        }
                        HStack(spacing: 16) {
                            StatCard(title: "Stock P&L (unrealized)",
                                     value: portfolio.stockUnrealizedPnL.signedCurrency) {
                                if let percent = portfolio.stockUnrealizedPnLPercent {
                                    PnLText(amount: portfolio.stockUnrealizedPnL, percent: percent)
                                }
                            }
                            StatCard(title: "Interest per year",
                                     value: portfolio.annualInterestIncome.compactCurrency) {
                                Text("From bonds and cash").foregroundStyle(.secondary)
                            }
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
