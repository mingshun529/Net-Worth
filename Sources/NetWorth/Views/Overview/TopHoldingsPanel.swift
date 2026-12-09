import SwiftUI
import NetWorthCore

/// Your five largest stock positions, with a link to the full list.
struct TopHoldingsPanel: View {
    let portfolio: Portfolio
    let onSeeAll: () -> Void

    private let limit = 5

    var body: some View {
        Panel(title: "Largest holdings") {
            if portfolio.stocks.count > limit {
                Button("See all \(portfolio.stocks.count)", action: onSeeAll)
                    .buttonStyle(.link)
            }
        } content: {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                GridRow {
                    header("Holding")
                    header("Value").gridColumnAlignment(.trailing)
                    header("Of assets").gridColumnAlignment(.trailing)
                    header("P&L").gridColumnAlignment(.trailing)
                }
                Divider()
                ForEach(portfolio.largestStocks(limit: limit)) { stock in
                    GridRow {
                        NameCell(name: stock.name, detail: stock.ticker)
                        Text(stock.value.currency).monospacedDigit()
                        Text(portfolio.shareOfAssets(stock.value)?.percent ?? "—")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        PnLText(amount: portfolio.position(of: stock).unrealizedPnL(at: stock.currentPrice),
                                percent: portfolio.position(of: stock).unrealizedPnLPercent(at: stock.currentPrice))
                    }
                }
            }
        }
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}
