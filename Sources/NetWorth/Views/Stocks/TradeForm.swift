import SwiftUI
import NetWorthCore

/// Add or edit one buy, sell or dividend, with a live preview of what it
/// does to the position.
struct TradeForm: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var draft: Trade
    let stockID: UUID

    init(trade: Trade, stockID: UUID) {
        _draft = State(initialValue: trade)
        self.stockID = stockID
    }

    private var stock: StockHolding? { store.portfolio.stock(id: stockID) }

    private var isNew: Bool {
        !(stock?.trades.contains { $0.id == draft.id } ?? false)
    }

    /// The stock as it would be with this trade saved.
    private var preview: StockHolding? {
        guard var stock else { return nil }
        stock.upsert(draft)
        return stock
    }

    private var previewPosition: PositionSummary? {
        preview.map { store.portfolio.position(of: $0) }
    }

    /// The first thing stopping the save: the trade itself, or what it does
    /// to the position (like selling more shares than you own).
    private var problem: String? {
        if draft.isAutomatic { return "Automatic dividends can't be edited" }
        return draft.validationProblems.first ?? previewPosition?.problems.first
    }

    var body: some View {
        FormSheet(
            title: isNew ? "Add trade" : "Edit trade",
            isNew: isNew,
            problem: problem,
            onSave: { store.saveTrade(draft, inStock: stockID) },
            onDelete: { store.deleteTrades(ids: [draft.id]) },
            canDelete: !draft.isAutomatic
        ) {
            if draft.isAutomatic {
                Section {
                    Label("Added automatically from the stock's dividend history and the shares you held. It updates itself when your trades or the tax setting change.",
                          systemImage: "sparkles")
                        .foregroundStyle(.secondary)
                }
            }
            Section {
                Picker("Type", selection: $draft.kind) {
                    ForEach(Trade.Kind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                DatePicker("Date", selection: $draft.date, displayedComponents: .date)

                if draft.kind == .dividend {
                    TextField("Amount received (USD)", value: $draft.amount, format: .lenientNumber)
                } else {
                    TextField("Shares", value: $draft.shares, format: .lenientNumber)
                    TextField("Price per share (USD)", value: $draft.price, format: .lenientNumber)
                }
                TextField("Fee (optional)", value: $draft.fee, format: .lenientNumber)
                TextField("Note (optional)", text: $draft.note)
            } header: {
                if let stock {
                    Text(stock.ticker.isEmpty ? stock.name : "\(stock.name) (\(stock.ticker))")
                }
            }

            if let position = previewPosition {
                Section("After this trade") {
                    if draft.kind != .dividend {
                        LabeledContent(draft.kind == .buy ? "You pay" : "You receive") {
                            Text(abs(draft.cashFlow).currency).monospacedDigit()
                        }
                    }
                    if draft.kind == .sell, let gain = position.realizedGain(forTrade: draft.id) {
                        LabeledContent("Realized on this sale") { PnLText(amount: gain.gain) }
                    }
                    LabeledContent("Shares held", value: position.shares.formatted())
                    LabeledContent("Average cost", value: position.averageCost?.currency ?? "—")
                }
            }
        }
    }
}
