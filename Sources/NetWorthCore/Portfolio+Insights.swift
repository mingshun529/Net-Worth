import Foundation

/// One part of your assets, e.g. "Stocks: $48,200, 60% of assets".
public struct AllocationSlice: Identifiable, Equatable {
    public let kind: ItemKind
    public let amount: Decimal
    /// Fraction of total assets (0.6 = 60%).
    public let share: Decimal

    public var id: ItemKind { kind }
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

    /// Your biggest stock positions by value.
    public func largestStocks(limit: Int) -> [StockHolding] {
        Array(stocks.sorted { $0.value > $1.value }.prefix(limit))
    }

    /// The stock with the highest P&L percentage (needs a cost to compare).
    public var bestPerformingStock: StockHolding? {
        stocksWithPercent.max { $0.percent < $1.percent }?.stock
    }

    /// The stock with the lowest P&L percentage (needs a cost to compare).
    public var worstPerformingStock: StockHolding? {
        stocksWithPercent.min { $0.percent < $1.percent }?.stock
    }

    private var stocksWithPercent: [(stock: StockHolding, percent: Decimal)] {
        stocks.compactMap { stock in
            stock.unrealizedPnLPercent.map { (stock, $0) }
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
