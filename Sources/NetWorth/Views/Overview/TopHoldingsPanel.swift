import SwiftUI
import NetWorthCore

/// Your five largest stock positions with unrealized, realized and total
/// return, plus a link to the full list.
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
                    header("Unrealized").gridColumnAlignment(.trailing)
                    header("Realized").gridColumnAlignment(.trailing)
                    header("Total return").gridColumnAlignment(.trailing)
                }
                Divider()
                ForEach(portfolio.largestStocks(limit: limit)) { stock in
                    let position = portfolio.position(of: stock)
                    GridRow {
                        NameCell(name: stock.name, detail: stock.ticker)
                        Text(stock.value.currency).monospacedDigit()
                        PnLText(amount: position.unrealizedPnL(at: stock.currentPrice))
                        PnLText(amount: position.realizedPnL)
                        PnLText(amount: position.totalReturn(at: stock.currentPrice),
                                percent: position.totalReturnPercent(at: stock.currentPrice))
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
