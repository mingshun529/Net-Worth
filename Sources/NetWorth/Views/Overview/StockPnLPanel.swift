import SwiftUI
import NetWorthCore

/// Stock P&L across all stocks: total return, split into realized,
/// unrealized and dividends, plus this year's realized profit.
/// "Today" P&L comes with price refresh (needs yesterday's close).
struct StockPnLPanel: View {
    let portfolio: Portfolio
    let onOpenStocks: () -> Void

    private var year: Int { Calendar.current.component(.year, from: .now) }

    var body: some View {
        Panel(title: "Stock P&L") {
            if portfolio.stocks.isEmpty {
                Text("Add stocks to see your gains and losses.")
                    .foregroundStyle(.secondary)
                Button("Add stocks", action: onOpenStocks)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Total return")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    PnLText(amount: portfolio.stockTotalReturn,
                            percent: portfolio.stockTotalReturnPercent)
                        .font(.title2.weight(.semibold))
                }
                Divider()
                if let today = portfolio.stockTodayPnL {
                    LabeledContent("Today") {
                        PnLText(amount: today, percent: portfolio.stockTodayPnLPercent)
                    }
                    .help("Change since the previous close, for stocks you hold")
                }
                LabeledContent("Realized") { PnLText(amount: portfolio.stockRealizedPnL) }
                LabeledContent("Unrealized") { PnLText(amount: portfolio.stockUnrealizedPnL) }
                if portfolio.stockDividends != 0 {
                    LabeledContent("Dividends") { PnLText(amount: portfolio.stockDividends) }
                }
                Divider()
                LabeledContent("Realized in \(String(year))") {
                    PnLText(amount: portfolio.stockRealizedPnL(inYear: year))
                }
                LabeledContent("Net invested", value: portfolio.stockNetInvested.currency)
                LabeledContent("Market value", value: portfolio.total(of: .stock).currency)
                if portfolio.openStocks.count > 1 {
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
