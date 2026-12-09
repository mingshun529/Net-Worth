import SwiftUI
import NetWorthCore

/// Stock P&L: total unrealized gain or loss, value vs cost,
/// and the best and worst performers.
/// "Today" P&L is added in Step 6 (needs live prices).
struct StockPnLPanel: View {
    let portfolio: Portfolio
    let onOpenStocks: () -> Void

    var body: some View {
        Panel(title: "Stock P&L") {
            if portfolio.stocks.isEmpty {
                Text("Add stocks to see your gains and losses.")
                    .foregroundStyle(.secondary)
                Button("Add stocks", action: onOpenStocks)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Unrealized")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    PnLText(amount: portfolio.stockUnrealizedPnL,
                            percent: portfolio.stockUnrealizedPnLPercent)
                        .font(.title2.weight(.semibold))
                }
                Divider()
                LabeledContent("Value", value: portfolio.total(of: .stock).currency)
                LabeledContent("Cost", value: portfolio.stockCostBasis.currency)
                if portfolio.stocks.count > 1 {
                    Divider()
                    performer("Best", portfolio.bestPerformingStock)
                    performer("Worst", portfolio.worstPerformingStock)
                }
            }
        }
    }

    @ViewBuilder
    private func performer(_ title: String, _ stock: StockHolding?) -> some View {
        if let stock, let percent = portfolio.position(of: stock).unrealizedPnLPercent(at: stock.currentPrice) {
            LabeledContent(title) {
                HStack(spacing: 6) {
                    Text(stock.ticker.isEmpty ? stock.name : stock.ticker)
                    Text(percent.signedPercent)
                        .foregroundStyle(percent >= 0 ? Color.green : Color.red)
                        .monospacedDigit()
                }
            }
        }
    }
}
