import SwiftUI
import NetWorthCore

/// Top of a stock's page: price, the cost-method switch, and the
/// position numbers in a grid (shares, value, cost, P&L, total return).
struct PositionHeader: View {
    let stock: StockHolding
    let position: PositionSummary
    @Binding var method: CostBasisMethod

    private var price: Decimal { stock.currentPrice }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(stock.name).font(.title2.weight(.semibold))
                    Text([stock.ticker, stock.assetType.title, stock.isClosed ? "Closed" : ""]
                        .filter { !$0.isEmpty }
                        .joined(separator: " · "))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    Text(price.currency)
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    TodayChangeText(amount: stock.todayChange, percent: stock.todayChangePercent)
                        .font(.callout)
                    if let updated = stock.priceUpdatedAt {
                        Text("Updated \(updated.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Picker("Cost method", selection: $method) {
                        Text("FIFO").tag(CostBasisMethod.fifo)
                        Text("Average").tag(CostBasisMethod.average)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 160)
                    .help("How the cost of sold shares is worked out. FIFO matches most brokers.")
                }
            }

            if let problem = position.problems.first {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }

            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    Metric(title: "Shares", value: position.shares.formatted())
                    Metric(title: "Market value", value: stock.value.currency)
                    Metric(title: method == .fifo ? "Average cost (FIFO)" : "Average cost",
                           value: position.averageCost?.currency ?? "—")
                    Metric(title: "Net invested", value: position.netInvested.currency)
                }
                GridRow {
                    Metric(title: "Realized P&L") { PnLText(amount: position.realizedPnL) }
                    Metric(title: "Unrealized P&L") {
                        PnLText(amount: position.unrealizedPnL(at: price),
                                percent: position.unrealizedPnLPercent(at: price))
                    }
                    Metric(title: "Dividends (after tax)") { PnLText(amount: position.dividends) }
                    Metric(title: "Total return", highlighted: true) {
                        PnLText(amount: position.totalReturn(at: price),
                                percent: position.totalReturnPercent(at: price))
                    }
                }
            }
        }
    }
}

/// A small labeled number tile.
private struct Metric<Value: View>: View {
    let title: String
    var highlighted = false
    @ViewBuilder var value: () -> Value

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            value()
                .font(.title3.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            highlighted ? Color.accentColor.opacity(0.10) : Color(nsColor: .controlBackgroundColor),
            in: RoundedRectangle(cornerRadius: 8)
        )
    }
}

extension Metric where Value == Text {
    init(title: String, value: String) {
        self.init(title: title) { Text(value).monospacedDigit() }
    }
}
