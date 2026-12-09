import Foundation

/// A stock, ETF or crypto position. Shares, cost and P&L are worked out
/// from its `trades`, the same way a broker does.
public struct StockHolding: PortfolioItem {
    public enum AssetType: String, Codable, CaseIterable, Sendable {
        case stock
        case etf
        case crypto

        public var title: String {
            switch self {
            case .stock: "Stock"
            case .etf: "ETF"
            case .crypto: "Crypto"
            }
        }
    }

    public static var kind: ItemKind { .stock }
    public static var storage: WritableKeyPath<Portfolio, [StockHolding]> { \.stocks }

    public var id: UUID
    public var name: String
    /// Market symbol, e.g. "AAPL" or "BTC-USD".
    public var ticker: String
    public var assetType: AssetType
    /// Every buy, sell and dividend, in the order they were entered.
    public var trades: [Trade]
    /// Latest price per share.
    public var currentPrice: Decimal
    /// The previous trading day's closing price, for "Today" P&L.
    /// Nil until prices have been refreshed (optional, so older files still load).
    public var previousClose: Decimal?
    /// When the price was last fetched from the price service.
    public var priceUpdatedAt: Date?

    public init(
        id: UUID = UUID(),
        name: String,
        ticker: String,
        assetType: AssetType = .stock,
        trades: [Trade] = [],
        currentPrice: Decimal,
        previousClose: Decimal? = nil,
        priceUpdatedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.ticker = ticker
        self.assetType = assetType
        self.trades = trades
        self.currentPrice = currentPrice
        self.previousClose = previousClose
        self.priceUpdatedAt = priceUpdatedAt
    }

    /// A holding that starts with a single buy, e.g. for quick entry.
    public init(
        id: UUID = UUID(),
        name: String,
        ticker: String,
        assetType: AssetType = .stock,
        shares: Decimal,
        averageCost: Decimal,
        currentPrice: Decimal,
        boughtOn date: Date = Calendar.current.startOfDay(for: .now)
    ) {
        let trades = shares > 0 ? [Trade.buy(shares, at: averageCost, on: date)] : []
        self.init(id: id, name: name, ticker: ticker, assetType: assetType, trades: trades, currentPrice: currentPrice)
    }

    public init() {
        self.init(name: "", ticker: "", currentPrice: 0)
    }

    // MARK: Position

    /// Shares, cost, realized and unrealized P&L, using a cost-basis method.
    public func position(_ method: CostBasisMethod) -> PositionSummary {
        PositionCalculator.summarize(trades, method: method)
    }

    /// Shares held now (the same whichever cost-basis method is used).
    public var shares: Decimal { position(.fifo).shares }

    public var value: Decimal { shares * currentPrice }

    /// True when every share has been sold. Its realized P&L still counts.
    public var isClosed: Bool { !trades.isEmpty && shares == 0 }

    // MARK: Prices

    /// Takes the latest price and previous close from a quote.
    public mutating func apply(_ quote: Quote, fetchedAt date: Date) {
        currentPrice = quote.price
        previousClose = quote.previousClose
        priceUpdatedAt = date
    }

    /// How much the shares you hold moved since the previous close.
    /// Nil when the previous close isn't known.
    public var todayChange: Decimal? {
        previousClose.map { shares * (currentPrice - $0) }
    }

    /// Price move since the previous close (0.012 = +1.2%).
    public var todayChangePercent: Decimal? {
        guard let previousClose, previousClose > 0 else { return nil }
        return (currentPrice - previousClose) / previousClose
    }

    // MARK: Changing trades

    /// Adds a trade, or replaces the one with the same id.
    public mutating func upsert(_ trade: Trade) {
        if let index = trades.firstIndex(where: { $0.id == trade.id }) {
            trades[index] = trade
        } else {
            trades.append(trade)
        }
    }

    public mutating func removeTrade(id: UUID) {
        trades.removeAll { $0.id == id }
    }

    // MARK: Checks

    public var validationProblems: [String] {
        var problems: [String] = []
        if !hasName { problems.append("Enter a name") }
        if trades.isEmpty { problems.append("Add at least one trade") }
        if currentPrice < 0 { problems.append("Price can't be negative") }
        problems += trades.flatMap(\.validationProblems)
        problems += position(.fifo).problems
        return problems
    }

    public func normalized() -> StockHolding {
        var copy = self
        copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.ticker = ticker.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return copy
    }
}
