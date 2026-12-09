import Foundation

/// A stock, ETF or crypto position: something with a ticker and a quantity.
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
    public var shares: Decimal
    /// Average price paid per share.
    public var averageCost: Decimal
    /// Latest price per share. Typed in for now; live prices come in Step 6.
    public var currentPrice: Decimal

    public init(
        id: UUID = UUID(),
        name: String,
        ticker: String,
        assetType: AssetType = .stock,
        shares: Decimal,
        averageCost: Decimal,
        currentPrice: Decimal
    ) {
        self.id = id
        self.name = name
        self.ticker = ticker
        self.assetType = assetType
        self.shares = shares
        self.averageCost = averageCost
        self.currentPrice = currentPrice
    }

    public init() {
        self.init(name: "", ticker: "", shares: 0, averageCost: 0, currentPrice: 0)
    }

    // MARK: Calculations

    public var value: Decimal { shares * currentPrice }

    /// Total amount paid for the shares you hold.
    public var costBasis: Decimal { shares * averageCost }

    /// Gain or loss on shares you still hold (not sold yet).
    public var unrealizedPnL: Decimal { value - costBasis }

    /// Unrealized P&L as a fraction of cost (0.25 = +25%). Nil when cost is 0.
    public var unrealizedPnLPercent: Decimal? {
        costBasis == 0 ? nil : unrealizedPnL / costBasis
    }

    public var validationProblems: [String] {
        var problems: [String] = []
        if !hasName { problems.append("Enter a name") }
        if shares <= 0 { problems.append("Enter how many shares you own") }
        if averageCost < 0 || currentPrice < 0 { problems.append("Prices can't be negative") }
        return problems
    }

    public func normalized() -> StockHolding {
        var copy = self
        copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.ticker = ticker.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return copy
    }
}
