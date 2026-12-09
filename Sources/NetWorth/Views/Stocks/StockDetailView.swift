import SwiftUI
import NetWorthCore

/// One stock's page: its position (like a broker shows it) and its trades.
struct StockDetailView: View {
    @EnvironmentObject private var store: PortfolioStore
    let stockID: UUID

    @State private var editingTrade: Trade?
    @State private var editingStock: StockHolding?

    var body: some View {
        Group {
            if let stock = store.portfolio.stock(id: stockID) {
                content(for: stock)
            } else {
                ContentUnavailableView("This stock was deleted", systemImage: "trash")
            }
        }
        .sheet(item: $editingTrade) { TradeForm(trade: $0, stockID: stockID) }
        .sheet(item: $editingStock) { StockForm(stock: $0) }
    }

    private func content(for stock: StockHolding) -> some View {
        let position = store.portfolio.position(of: stock)
        return VStack(alignment: .leading, spacing: 0) {
            PositionHeader(
                stock: stock,
                position: position,
                method: Binding(
                    get: { store.portfolio.costBasisMethod },
                    set: { store.setCostBasisMethod($0) }
                )
            )
            .padding(20)

            Divider()

            HStack {
                Text("Trades").font(.headline)
                Text("\(stock.trades.count)").foregroundStyle(.secondary)
                Spacer()
                Button {
                    editingTrade = newTrade(for: stock)
                } label: {
                    Label("Add trade", systemImage: "plus")
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)

            TradeTable(
                stock: stock,
                position: position,
                onEdit: { editingTrade = $0 },
                onDelete: { store.deleteTrades(ids: $0) }
            )
        }
        .navigationTitle(stock.ticker.isEmpty ? stock.name : stock.ticker)
        .navigationSubtitle(stock.name)
        .toolbar {
            Button {
                editingStock = stock
            } label: {
                Label("Edit details", systemImage: "pencil")
            }
            .help("Change name, ticker, type or price")

            Button {
                editingTrade = newTrade(for: stock)
            } label: {
                Label("Add trade", systemImage: "plus")
            }
            .help("Add a buy, sell or dividend")
        }
    }

    /// A new buy for today at the current price, ready to adjust.
    private func newTrade(for stock: StockHolding) -> Trade {
        .buy(0, at: stock.currentPrice, on: Calendar.current.startOfDay(for: .now))
    }
}
