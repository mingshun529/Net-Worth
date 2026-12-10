import Foundation

/// One part of your assets, e.g. "Stocks: $48,200, 60% of assets".
public struct AllocationSlice: Identifiable, Equatable {
    public let kind: ItemKind
    public let amount: Decimal
    /// Fraction of total assets (0.6 = 60%).
    public let share: Decimal

    public var id: ItemKind { kind }
}

/// One stock's slice of your stocks, e.g. "NVDA: $3,100, 24%".
public struct HoldingSlice: Identifiable, Equatable {
    public let stockID: UUID
    public let name: String
    public let ticker: String
    public let value: Decimal
    /// Fraction of all your stocks' value (0.24 = 24%).
    public let share: Decimal

    public var id: UUID { stockID }
    /// The ticker, or the name if there's no ticker.
    public var label: String { ticker.isEmpty ? name : ticker }
}

/// Numbers for the Overview screen. Kept in Core so the screen only displays them.
extension Portfolio {
    /// How your assets are split across kinds, largest first. Debts aren't
    /// included. Empty when you have no assets.
    public var allocation: [AllocationSlice] {
        let assets = totalAssets
        guard assets > 0 else { return [] }
        return ItemKind.allCases
            .filter { !$0.section.isLiability }
            .map { AllocationSlice(kind: $0, amount: total(of: $0), share: total(of: $0) / assets) }
            .filter { $0.amount > 0 }
            .sorted { $0.amount > $1.amount }
    }

    /// What fraction of your total assets an amount is (0.25 = 25%).
    /// Nil when you have no assets.
    public func shareOfAssets(_ amount: Decimal) -> Decimal? {
        totalAssets > 0 ? amount / totalAssets : nil
    }

    // MARK: Stocks

    /// Every stock you hold with its share of your stocks, largest first.
    /// Empty when your stocks are worth nothing.
    public var holdingSlices: [HoldingSlice] {
        let total = openStocks.sum(\.value)
        guard total > 0 else { return [] }
        return openStocks
            .filter { $0.value > 0 }
            .sorted { $0.value > $1.value }
            .map { HoldingSlice(stockID: $0.id, name: $0.name, ticker: $0.normalizedTicker,
                                value: $0.value, share: $0.value / total) }
    }

    /// Your biggest open stock positions by value.
    public func largestStocks(limit: Int) -> [StockHolding] {
        Array(openStocks.sorted { $0.value > $1.value }.prefix(limit))
    }

    /// The open stock with the highest unrealized P&L percentage.
    public var bestPerformingStock: StockHolding? {
        stocksWithPercent.max { $0.percent < $1.percent }?.stock
    }

    /// The open stock with the lowest unrealized P&L percentage.
    public var worstPerformingStock: StockHolding? {
        stocksWithPercent.min { $0.percent < $1.percent }?.stock
    }

    private var stocksWithPercent: [(stock: StockHolding, percent: Decimal)] {
        openStocks.compactMap { stock in
            position(of: stock).unrealizedPnLPercent(at: stock.currentPrice).map { (stock, $0) }
        }
    }

    // MARK: Interest

    /// Interest you pay per year on debts.
    public var annualDebtInterest: Decimal {
        debts.sum { $0.annualInterestCost }
    }

    /// Interest earned minus interest paid, per year.
    public var netAnnualInterest: Decimal {
        annualInterestIncome - annualDebtInterest
    }

    /// Bonds that mature on or after `date`, soonest first.
    public func upcomingMaturities(after date: Date, limit: Int) -> [BondHolding] {
        let upcoming = bonds
            .filter { ($0.maturityDate ?? .distantPast) >= date }
            .sorted { $0.maturitySortDate < $1.maturitySortDate }
        return Array(upcoming.prefix(limit))
    }
}
