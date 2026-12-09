import Foundation

/// Your totals on one day. One snapshot is kept per day; the charts in
/// Step 7 draw the net worth curve and P&L curve from these.
public struct NetWorthSnapshot: Codable, Equatable, Identifiable {
    /// The start of the day this snapshot belongs to.
    public var date: Date
    public var totalAssets: Decimal
    public var totalDebts: Decimal
    public var stockValue: Decimal
    public var stockCostBasis: Decimal
    /// Realized profit and dividends so far. Nil in snapshots saved before
    /// trades were tracked (file format 1).
    public var stockRealizedPnL: Decimal?
    public var stockDividends: Decimal?

    public var id: Date { date }
    public var netWorth: Decimal { totalAssets - totalDebts }
    public var stockUnrealizedPnL: Decimal { stockValue - stockCostBasis }

    /// Realized + unrealized + dividends on that day (for the P&L curve).
    public var stockTotalReturn: Decimal {
        (stockRealizedPnL ?? 0) + stockUnrealizedPnL + (stockDividends ?? 0)
    }

    public init(
        date: Date,
        totalAssets: Decimal,
        totalDebts: Decimal,
        stockValue: Decimal,
        stockCostBasis: Decimal,
        stockRealizedPnL: Decimal? = nil,
        stockDividends: Decimal? = nil
    ) {
        self.date = date
        self.totalAssets = totalAssets
        self.totalDebts = totalDebts
        self.stockValue = stockValue
        self.stockCostBasis = stockCostBasis
        self.stockRealizedPnL = stockRealizedPnL
        self.stockDividends = stockDividends
    }

    /// Takes the current totals from a portfolio.
    public init(of portfolio: Portfolio, day: Date) {
        self.init(
            date: day,
            totalAssets: portfolio.totalAssets,
            totalDebts: portfolio.totalDebts,
            stockValue: portfolio.total(of: .stock),
            stockCostBasis: portfolio.stockCostBasis,
            stockRealizedPnL: portfolio.stockRealizedPnL,
            stockDividends: portfolio.stockDividends
        )
    }
}

/// How much net worth moved compared with an earlier day.
public struct NetWorthChange: Equatable {
    public let amount: Decimal
    /// The day being compared against.
    public let since: Date

    public init(amount: Decimal, since: Date) {
        self.amount = amount
        self.since = since
    }
}

/// The list of daily snapshots, oldest first.
public struct NetWorthHistory: Codable, Equatable {
    public private(set) var snapshots: [NetWorthSnapshot]

    public init(snapshots: [NetWorthSnapshot] = []) {
        self.snapshots = snapshots.sorted { $0.date < $1.date }
    }

    public var isEmpty: Bool { snapshots.isEmpty }
    public var first: NetWorthSnapshot? { snapshots.first }
    public var latest: NetWorthSnapshot? { snapshots.last }

    /// Saves today's totals. If there's already a snapshot for that day it's
    /// replaced, so each day keeps only its latest numbers.
    public mutating func record(_ portfolio: Portfolio, at date: Date, calendar: Calendar = .current) {
        let day = calendar.startOfDay(for: date)
        let snapshot = NetWorthSnapshot(of: portfolio, day: day)

        if let index = snapshots.firstIndex(where: { $0.date == day }) {
            snapshots[index] = snapshot
        } else {
            snapshots.append(snapshot)
            snapshots.sort { $0.date < $1.date }
        }
    }

    /// How much `currentNetWorth` differs from about `days` days ago.
    ///
    /// Compares with the latest snapshot on or before that day. If history
    /// doesn't go back that far, compares with the oldest snapshot instead.
    /// Nil when there's no snapshot from before today yet.
    public func change(
        to currentNetWorth: Decimal,
        overDays days: Int,
        from now: Date,
        calendar: Calendar = .current
    ) -> NetWorthChange? {
        let today = calendar.startOfDay(for: now)
        let earlier = snapshots.filter { $0.date < today }
        guard let oldest = earlier.first,
              let target = calendar.date(byAdding: .day, value: -days, to: today)
        else { return nil }

        let baseline = earlier.last { $0.date <= target } ?? oldest
        return NetWorthChange(amount: currentNetWorth - baseline.netWorth, since: baseline.date)
    }
}
