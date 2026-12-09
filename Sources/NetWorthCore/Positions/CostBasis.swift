import Foundation

/// How the cost of sold shares is worked out. Changes realized vs unrealized
/// P&L, but never the total return.
public enum CostBasisMethod: String, Codable, CaseIterable, Sendable {
    /// First in, first out: a sale uses up your oldest shares first.
    /// This is what most brokers show.
    case fifo
    /// Every share costs the same average; a sale doesn't change it.
    case average

    public var title: String {
        switch self {
        case .fifo: "FIFO (first in, first out)"
        case .average: "Average cost"
        }
    }

    /// Creates the tracker that implements this method (strategy pattern).
    func makeTracker() -> any CostBasisTracker {
        switch self {
        case .fifo: FIFOTracker()
        case .average: AverageCostTracker()
        }
    }
}

/// Keeps track of the shares you hold and what they cost, using one
/// cost-basis method. `PositionCalculator` feeds it buys and sells.
protocol CostBasisTracker {
    var shares: Decimal { get }
    var totalCost: Decimal { get }

    /// Adds shares bought for `cost` in total (fees included).
    mutating func add(shares: Decimal, cost: Decimal)

    /// Removes sold shares and returns what they cost.
    /// `shares` must not be more than the shares held.
    mutating func remove(shares: Decimal) -> Decimal
}

/// FIFO: remembers each purchase as a separate lot and sells the oldest first.
struct FIFOTracker: CostBasisTracker {
    private struct Lot {
        var shares: Decimal
        let costPerShare: Decimal
    }

    private var lots: [Lot] = []

    var shares: Decimal { lots.sum { $0.shares } }
    var totalCost: Decimal { lots.sum { $0.shares * $0.costPerShare } }

    mutating func add(shares: Decimal, cost: Decimal) {
        guard shares > 0 else { return }
        lots.append(Lot(shares: shares, costPerShare: cost / shares))
    }

    mutating func remove(shares: Decimal) -> Decimal {
        var remaining = shares
        var cost = Decimal.zero
        while remaining > 0, !lots.isEmpty {
            let taken = min(remaining, lots[0].shares)
            cost += taken * lots[0].costPerShare
            lots[0].shares -= taken
            remaining -= taken
            if lots[0].shares == 0 { lots.removeFirst() }
        }
        return cost
    }
}

/// Average cost: one pool of shares with one average price.
struct AverageCostTracker: CostBasisTracker {
    private(set) var shares: Decimal = 0
    private(set) var totalCost: Decimal = 0

    mutating func add(shares: Decimal, cost: Decimal) {
        self.shares += shares
        totalCost += cost
    }

    mutating func remove(shares: Decimal) -> Decimal {
        guard self.shares > 0 else { return 0 }
        // Selling everything takes the exact remaining cost (no rounding leftovers).
        let cost = shares == self.shares ? totalCost : totalCost * shares / self.shares
        self.shares -= shares
        totalCost -= cost
        return cost
    }
}
