import Foundation

/// One buy, sell or dividend for a stock, like a line in your broker's
/// trade history. A stock's shares, cost and P&L are all worked out from these.
public struct Trade: Identifiable, Codable, Hashable {
    public enum Kind: String, Codable, CaseIterable, Identifiable, Sendable {
        case buy
        case sell
        case dividend

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .buy: "Buy"
            case .sell: "Sell"
            case .dividend: "Dividend"
            }
        }
    }

    public var id: UUID
    public var kind: Kind
    public var date: Date
    /// Number of shares bought or sold. Not used for dividends.
    public var shares: Decimal
    /// Price per share. Not used for dividends.
    public var price: Decimal
    /// Total cash received. Used for dividends only.
    public var amount: Decimal
    /// Broker fee or commission, if any.
    public var fee: Decimal
    public var note: String
    /// Set on dividends the app adds automatically ("TICKER|ex-date"), so
    /// they can be updated without creating duplicates. Nil for your own entries.
    public var autoKey: String?

    public init(
        id: UUID = UUID(),
        kind: Kind,
        date: Date,
        shares: Decimal = 0,
        price: Decimal = 0,
        amount: Decimal = 0,
        fee: Decimal = 0,
        note: String = "",
        autoKey: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.date = date
        self.shares = shares
        self.price = price
        self.amount = amount
        self.fee = fee
        self.note = note
        self.autoKey = autoKey
    }

    /// True for dividends the app added automatically.
    public var isAutomatic: Bool { autoKey != nil }

    // MARK: Shortcuts, e.g. `.buy(10, at: 150, on: date)`

    public static func buy(_ shares: Decimal, at price: Decimal, on date: Date, fee: Decimal = 0, note: String = "") -> Trade {
        Trade(kind: .buy, date: date, shares: shares, price: price, fee: fee, note: note)
    }

    public static func sell(_ shares: Decimal, at price: Decimal, on date: Date, fee: Decimal = 0, note: String = "") -> Trade {
        Trade(kind: .sell, date: date, shares: shares, price: price, fee: fee, note: note)
    }

    public static func dividend(_ amount: Decimal, on date: Date, note: String = "") -> Trade {
        Trade(kind: .dividend, date: date, amount: amount, note: note)
    }

    // MARK: Money

    /// Shares × price for buys and sells; the cash amount for dividends.
    public var grossAmount: Decimal {
        kind == .dividend ? amount : shares * price
    }

    /// Money into your pocket (+) or out of it (−), after fees.
    public var cashFlow: Decimal {
        switch kind {
        case .buy: -(grossAmount + fee)
        case .sell: grossAmount - fee
        case .dividend: amount - fee
        }
    }

    /// What needs fixing before this trade can be saved.
    public var validationProblems: [String] {
        var problems: [String] = []
        switch kind {
        case .buy, .sell:
            if shares <= 0 { problems.append("Enter the number of shares") }
            if price < 0 { problems.append("Price can't be negative") }
        case .dividend:
            if amount <= 0 { problems.append("Enter the dividend amount") }
        }
        if fee < 0 { problems.append("Fee can't be negative") }
        return problems
    }
}
