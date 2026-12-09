import SwiftUI
import NetWorthCore

/// Stocks, ETFs and crypto: one row per stock with its value and P&L.
struct StockListView: View {
    @EnvironmentObject private var store: PortfolioStore
    /// Opens a stock's page (double-click or "Open").
    let onOpen: (UUID) -> Void
    @State private var selection = Set<UUID>()
    @State private var sortOrder = [KeyPathComparator(\StockRow.value, order: .reverse)]
    @State private var editing: StockHolding?

    private var rows: [StockRow] {
        store.portfolio.stocks
            .map { StockRow(stock: $0, position: store.portfolio.position(of: $0)) }
            .sorted(using: sortOrder)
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
        let portfolio = store.portfolio
        return HStack(spacing: 28) {
            LabeledContent("Value", value: portfolio.total(of: .stock).currency)
            if let today = portfolio.stockTodayPnL {
                LabeledContent("Today") { PnLText(amount: today, percent: portfolio.stockTodayPnLPercent) }
            }
            LabeledContent("Unrealized") { PnLText(amount: portfolio.stockUnrealizedPnL) }
            LabeledContent("Realized") { PnLText(amount: portfolio.stockRealizedPnL) }
            LabeledContent("Total return") {
                PnLText(amount: portfolio.stockTotalReturn, percent: portfolio.stockTotalReturnPercent)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var table: some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Name", value: \.name) { NameCell(name: $0.name, detail: $0.detail) }
                .width(min: 150, ideal: 200)
            TableColumn("Shares", value: \.shares) { Text($0.shares.formatted()).monospacedDigit() }
                .width(min: 60, ideal: 80)
            TableColumn("Avg cost", value: \.averageCost) { Text($0.averageCost.currency).monospacedDigit() }
                .width(min: 70, ideal: 90)
            TableColumn("Price", value: \.price) { Text($0.price.currency).monospacedDigit() }
                .width(min: 70, ideal: 90)
            TableColumn("Value", value: \.value) { Text($0.value.currency).monospacedDigit().fontWeight(.medium) }
                .width(min: 80, ideal: 100)
            TableColumn("Today", value: \.todaySort) { row in
                if let today = row.stock.todayChange {
                    PnLText(amount: today, percent: row.stock.todayChangePercent)
                } else {
                    Text("—").foregroundStyle(.secondary)
                }
            }
            .width(min: 90, ideal: 130)
            TableColumn("Unrealized", value: \.unrealized) { PnLText(amount: $0.unrealized) }
                .width(min: 80, ideal: 100)
            TableColumn("Realized", value: \.realized) { PnLText(amount: $0.realized) }
                .width(min: 80, ideal: 100)
            TableColumn("Total return", value: \.totalReturn) {
                PnLText(amount: $0.totalReturn, percent: $0.totalReturnPercent)
            }
            .width(min: 120, ideal: 160)
        }
        .itemTableActions(
            selection: selection,
            onOpen: onOpen,
            editTitle: "Edit details…",
            onEdit: { id in editing = store.portfolio.stock(id: id) },
            onDelete: store.delete
        )
    }
}

/// One table row: a stock and its numbers, worked out once per redraw.
/// Plain properties so every column can be sorted.
struct StockRow: Identifiable {
    let stock: StockHolding
    let position: PositionSummary

    var id: UUID { stock.id }
    var name: String { stock.name }
    var detail: String {
        let parts = [stock.ticker, stock.assetType.title] + (stock.isClosed ? ["Closed"] : [])
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }
    var shares: Decimal { position.shares }
    var averageCost: Decimal { position.averageCost ?? 0 }
    var price: Decimal { stock.currentPrice }
    var value: Decimal { stock.value }
    var unrealized: Decimal { position.unrealizedPnL(at: price) }
    var todaySort: Decimal { stock.todayChange ?? 0 }
    var realized: Decimal { position.realizedPnL }
    var totalReturn: Decimal { position.totalReturn(at: price) }
    var totalReturnPercent: Decimal? { position.totalReturnPercent(at: price) }
}

struct StockForm: View {
    @EnvironmentObject private var store: PortfolioStore
    @Environment(\.marketData) private var marketData
    @State private var draft: StockHolding
    /// For a new stock: its first purchase. Shares and cost come from trades.
    @State private var firstBuy = Trade.buy(0, at: 0, on: .now)
    @State private var priceStatus: PriceStatus = .idle

    private enum PriceStatus: Equatable {
        case idle
        case loading
        case loaded(Quote)
        case failed(String)
    }

    init(stock: StockHolding) {
        _draft = State(initialValue: stock)
    }

    /// The stock as it will be saved (a new stock gets its first buy).
    private var result: StockHolding {
        guard isNew else { return draft }
        var stock = draft
        stock.trades = [firstBuy]
        return stock
    }

    private var isNew: Bool { !store.contains(id: draft.id) }

    var body: some View {
        let stock = result
        let position = stock.position(store.portfolio.costBasisMethod)
        FormSheet(
            title: isNew ? "Add stock" : "Edit stock",
            isNew: isNew,
            problem: stock.validationProblems.first,
            onSave: { store.save(result) },
            onDelete: { store.delete(ids: [draft.id]) }
        ) {
            if isNew {
                StockSearchSection(onPick: fill)
            }

            Section("Details") {
                Picker("Type", selection: $draft.assetType) {
                    ForEach(StockHolding.AssetType.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                TextField("Name", text: $draft.name, prompt: Text("Apple Inc."))
                TextField("Ticker", text: $draft.ticker, prompt: Text(draft.assetType == .crypto ? "BTC-USD" : "AAPL"))
            }

            if isNew {
                Section("First buy") {
                    DatePicker("Date", selection: $firstBuy.date, displayedComponents: .date)
                    TextField("Shares", value: $firstBuy.shares, format: .lenientNumber)
                    TextField("Price paid per share (USD)", value: $firstBuy.price, format: .lenientNumber)
                    TextField("Fee (optional)", value: $firstBuy.fee, format: .lenientNumber)
                }
            } else {
                Section("Your position") {
                    LabeledContent("Shares", value: position.shares.formatted())
                    LabeledContent("Average cost", value: position.averageCost?.currency ?? "—")
                    LabeledContent("Realized P&L") { PnLText(amount: position.realizedPnL) }
                    Text("Worked out from \(stock.trades.count) trade\(stock.trades.count == 1 ? "" : "s"). Add or change buys and sells on the stock's page.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Price") {
                HStack {
                    TextField("Current price (USD)", value: $draft.currentPrice, format: .lenientNumber)
                    Button {
                        Task { await loadPrice() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.borderless)
                    .help("Get the latest price for this ticker")
                    .disabled(draft.ticker.trimmingCharacters(in: .whitespaces).isEmpty || priceStatus == .loading)
                }
                priceStatusRow
            }

            Section {
                LabeledContent("Value", value: stock.value.currency)
                LabeledContent("Unrealized P&L") {
                    PnLText(amount: position.unrealizedPnL(at: stock.currentPrice),
                            percent: position.unrealizedPnLPercent(at: stock.currentPrice))
                }
            }
        }
    }

    @ViewBuilder private var priceStatusRow: some View {
        switch priceStatus {
        case .idle:
            EmptyView()
        case .loading:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Getting the latest price…").foregroundStyle(.secondary)
            }
        case .loaded(let quote):
            if let time = quote.marketTime {
                Text("Price as of \(time.formatted(date: .abbreviated, time: .shortened))")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            if quote.isNonUSD, let currency = quote.currency {
                Label("This price is in \(currency). Amounts in this app are in USD.",
                      systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.orange)
            }
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(.orange)
        }
    }

    /// Fills the form from a search result, then fetches its price.
    private func fill(from result: SecuritySearchResult) {
        draft.name = result.name
        draft.ticker = result.symbol
        draft.assetType = result.assetType
        Task { await loadPrice() }
    }

    private func loadPrice() async {
        let ticker = draft.ticker.trimmingCharacters(in: .whitespaces).uppercased()
        guard !ticker.isEmpty else { return }

        priceStatus = .loading
        do {
            let quote = try await marketData.quote(for: ticker)
            // Ignore the answer if the ticker was changed while waiting.
            guard draft.ticker.trimmingCharacters(in: .whitespaces).uppercased() == ticker else { return }
            draft.apply(quote, fetchedAt: .now)
            priceStatus = .loaded(quote)
        } catch {
            priceStatus = .failed(error.localizedDescription)
        }
    }
}
