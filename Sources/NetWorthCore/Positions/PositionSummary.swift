import Foundation

/// Profit or loss from one sale.
public struct RealizedGain: Equatable {
    /// The sell trade this gain came from.
    public let tradeID: UUID
    public let date: Date
    public let shares: Decimal
    /// Cash received, after fees.
    public let proceeds: Decimal
    /// What the sold shares cost (depends on the cost-basis method).
    public let cost: Decimal

    public var gain: Decimal { proceeds - cost }
}

extension PositionSummary {
    /// The realized gain from one sell trade, if it's a sale.
    public func realizedGain(forTrade id: UUID) -> RealizedGain? {
        realizedGains.first { $0.tradeID == id }
    }
}

/// A dividend received.
public struct DividendPayment: Equatable {
    public let date: Date
    /// Cash received, after fees.
    public let amount: Decimal
}

/// Everything about one stock position, worked out from its trades:
/// the same kind of numbers a broker shows.
public struct PositionSummary: Equatable {
    /// Shares you hold now.
    public internal(set) var shares: Decimal = 0
    /// What the shares you hold cost, fees included.
    public internal(set) var costBasis: Decimal = 0
    /// One entry per sale.
    public internal(set) var realizedGains: [RealizedGain] = []
    public internal(set) var dividendPayments: [DividendPayment] = []
    /// Money put in minus money taken out by selling (what brokers call
    /// "total contributions"). Dividends aren't included.
    public internal(set) var netInvested: Decimal = 0
    public internal(set) var totalFees: Decimal = 0
    /// Problems found in the trades, e.g. selling more shares than owned.
    public internal(set) var problems: [String] = []

    public init() {}

    // MARK: Cost

    /// Cost per share you hold. Nil when you hold no shares.
    public var averageCost: Decimal? {
        shares > 0 ? costBasis / shares : nil
    }

    // MARK: P&L

    /// Profit from everything sold so far.
    public var realizedPnL: Decimal { realizedGains.sum { $0.gain } }

    /// Profit from sales during one calendar year (e.g. for taxes).
    public func realizedPnL(inYear year: Int, calendar: Calendar = .current) -> Decimal {
        realizedGains
            .filter { calendar.component(.year, from: $0.date) == year }
            .sum { $0.gain }
    }

    public var dividends: Decimal { dividendPayments.sum { $0.amount } }

    /// Gain or loss on the shares you still hold, at `price`.
    public func unrealizedPnL(at price: Decimal) -> Decimal {
        shares * price - costBasis
    }

    /// Unrealized P&L as a fraction of cost (0.25 = +25%). Nil when cost is 0.
    public func unrealizedPnLPercent(at price: Decimal) -> Decimal? {
        costBasis > 0 ? unrealizedPnL(at: price) / costBasis : nil
    }

    /// Realized + unrealized + dividends: everything this stock has made you.
    public func totalReturn(at price: Decimal) -> Decimal {
        realizedPnL + unrealizedPnL(at: price) + dividends
    }

    /// Total return as a fraction of net invested. Nil when nothing is invested.
    public func totalReturnPercent(at price: Decimal) -> Decimal? {
        netInvested > 0 ? totalReturn(at: price) / netInvested : nil
    }
}
