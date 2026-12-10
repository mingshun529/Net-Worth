import SwiftUI
import NetWorthCore

/// A stock's trades, newest first, like a broker's trade history.
struct TradeTable: View {
    let stock: StockHolding
    let position: PositionSummary
    let onEdit: (Trade) -> Void
    let onDelete: (Set<UUID>) -> Void

    @State private var selection = Set<UUID>()

    /// Newest first. Same-day trades show the latest-entered first.
    private var rows: [TradeRow] {
        PositionCalculator.inDateOrder(stock.trades)
            .reversed()
            .map { TradeRow(trade: $0, realized: position.realizedGain(forTrade: $0.id)?.gain) }
    }

    var body: some View {
        if stock.trades.isEmpty {
            ContentUnavailableView("No trades yet", systemImage: "list.bullet",
                                   description: Text("Add a buy to start tracking this stock."))
        } else {
            Table(rows, selection: $selection) {
                TableColumn("Date") { Text($0.trade.date.formatted(date: .abbreviated, time: .omitted)) }
                    .width(min: 90, ideal: 100)
                TableColumn("Type") { TradeKindBadge(kind: $0.trade.kind) }
                    .width(min: 60, ideal: 70)
                TableColumn("Shares") { row in
                    Text(row.trade.kind == .dividend ? "—" : row.signedShares).monospacedDigit()
                }
                .width(min: 70, ideal: 90)
                TableColumn("Price") { row in
                    Text(row.trade.kind == .dividend ? "—" : row.trade.price.currency).monospacedDigit()
                }
                .width(min: 70, ideal: 90)
                TableColumn("Fee / tax") { row in
                    Text(row.trade.fee == 0 ? "—" : row.trade.fee.currency).monospacedDigit()
                }
                .width(min: 50, ideal: 60)
                TableColumn("Cash") { PnLText(amount: $0.trade.cashFlow) }
                    .width(min: 90, ideal: 110)
                TableColumn("Realized") { row in
                    if let realized = row.realized {
                        PnLText(amount: realized)
                    } else {
                        Text("—").foregroundStyle(.secondary)
                    }
                }
                .width(min: 80, ideal: 100)
                TableColumn("Note") { Text($0.trade.note).foregroundStyle(.secondary).help($0.trade.note) }
            }
            .itemTableActions(
                selection: selection,
                onEdit: { id in
                    if let trade = stock.trades.first(where: { $0.id == id }) { onEdit(trade) }
                },
                onDelete: onDelete
            )
        }
    }
}

/// One line in the trade table.
struct TradeRow: Identifiable {
    let trade: Trade
    /// Profit or loss from this sale; nil for buys and dividends.
    let realized: Decimal?

    var id: UUID { trade.id }

    var signedShares: String {
        let sign = trade.kind == .sell ? "−" : "+"
        return sign + trade.shares.formatted()
    }
}

/// "Buy", "Sell" or "Dividend" as a small colored tag.
struct TradeKindBadge: View {
    let kind: Trade.Kind

    var body: some View {
        Text(kind.title)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .foregroundStyle(color)
            .background(color.opacity(0.15), in: Capsule())
    }

    private var color: Color {
        switch kind {
        case .buy: .blue
        case .sell: .orange
        case .dividend: .green
        }
    }
}
