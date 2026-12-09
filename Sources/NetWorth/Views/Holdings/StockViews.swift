import SwiftUI
import NetWorthCore

/// Stocks, ETFs and crypto: table with value and P&L per holding.
struct StockListView: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var selection = Set<UUID>()
    @State private var sortOrder = [KeyPathComparator(\StockHolding.value, order: .reverse)]
    @State private var editing: StockHolding?

    private var rows: [StockHolding] {
        store.portfolio.stocks.sorted(using: sortOrder)
    }

    var body: some View {
        ItemListScreen(kind: .stock, onAdd: { editing = StockHolding() }) {
            VStack(spacing: 0) {
                summary
                Divider()
                table
            }
        }
        .sheet(item: $editing) { StockForm(stock: $0) }
    }

    private var summary: some View {
        HStack(spacing: 28) {
            LabeledContent("Value", value: store.portfolio.total(of: .stock).currency)
            LabeledContent("Cost", value: store.portfolio.stockCostBasis.currency)
            LabeledContent("Unrealized P&L") {
                PnLText(amount: store.portfolio.stockUnrealizedPnL,
                        percent: store.portfolio.stockUnrealizedPnLPercent)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var table: some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Name", value: \.name) { NameCell(name: $0.name, detail: $0.ticker) }
                .width(min: 150, ideal: 200)
            TableColumn("Type", value: \.assetType.title)
                .width(min: 50, ideal: 60)
            TableColumn("Shares", value: \.shares) { Text($0.shares.formatted()).monospacedDigit() }
                .width(min: 60, ideal: 80)
            TableColumn("Avg cost", value: \.averageCost) { Text($0.averageCost.currency).monospacedDigit() }
                .width(min: 70, ideal: 90)
            TableColumn("Price", value: \.currentPrice) { Text($0.currentPrice.currency).monospacedDigit() }
                .width(min: 70, ideal: 90)
            TableColumn("Value", value: \.value) { Text($0.value.currency).monospacedDigit().fontWeight(.medium) }
                .width(min: 90, ideal: 110)
            TableColumn("P&L", value: \.unrealizedPnL) {
                PnLText(amount: $0.unrealizedPnL, percent: $0.unrealizedPnLPercent)
            }
            .width(min: 120, ideal: 170)
        }
        .itemTableActions(
            selection: selection,
            onEdit: { id in editing = store.portfolio.stocks.first { $0.id == id } },
            onDelete: store.delete
        )
    }
}

struct StockForm: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var draft: StockHolding

    init(stock: StockHolding) {
        _draft = State(initialValue: stock)
    }

    var body: some View {
        let isNew = !store.contains(id: draft.id)
        FormSheet(
            title: isNew ? "Add stock" : "Edit stock",
            isNew: isNew,
            canSave: draft.isValid,
            onSave: { store.save(draft) },
            onDelete: { store.delete(ids: [draft.id]) }
        ) {
            Picker("Type", selection: $draft.assetType) {
                ForEach(StockHolding.AssetType.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            TextField("Name", text: $draft.name, prompt: Text("Apple"))
            TextField("Ticker", text: $draft.ticker, prompt: Text(draft.assetType == .crypto ? "BTC-USD" : "AAPL"))
            TextField("Shares", value: $draft.shares, format: .number)
            TextField("Average cost per share (USD)", value: $draft.averageCost, format: .number)
            TextField("Current price (USD)", value: $draft.currentPrice, format: .number)
            Section {
                LabeledContent("Value", value: draft.value.currency)
                LabeledContent("Unrealized P&L") {
                    PnLText(amount: draft.unrealizedPnL, percent: draft.unrealizedPnLPercent)
                }
            }
        }
    }
}
