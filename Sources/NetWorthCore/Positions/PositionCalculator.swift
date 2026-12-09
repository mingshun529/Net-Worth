import Foundation

/// Replays a stock's trades in date order to work out its position.
public enum PositionCalculator {
    public static func summarize(_ trades: [Trade], method: CostBasisMethod) -> PositionSummary {
        var tracker = method.makeTracker()
        var summary = PositionSummary()

        for trade in inDateOrder(trades) {
            summary.totalFees += trade.fee

            switch trade.kind {
            case .buy:
                let cost = trade.grossAmount + trade.fee
                tracker.add(shares: trade.shares, cost: cost)
                summary.netInvested += cost

            case .sell:
                var sold = trade.shares
                if sold > tracker.shares {
                    summary.problems.append(
                        "On \(trade.date.formatted(date: .abbreviated, time: .omitted)) you sold \(sold) shares, but only had \(tracker.shares)."
                    )
                    sold = tracker.shares
                }
                let proceeds = sold * trade.price - trade.fee
                let cost = tracker.remove(shares: sold)
                summary.realizedGains.append(
                    RealizedGain(tradeID: trade.id, date: trade.date, shares: sold, proceeds: proceeds, cost: cost)
                )
                summary.netInvested -= proceeds

            case .dividend:
                summary.dividendPayments.append(
                    DividendPayment(date: trade.date, amount: trade.amount - trade.fee)
                )
            }
        }

        summary.shares = tracker.shares
        summary.costBasis = tracker.totalCost
        return summary
    }

    /// Oldest first. Trades on the same day keep the order they were entered.
    public static func inDateOrder(_ trades: [Trade]) -> [Trade] {
        trades.enumerated()
            .sorted { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }
            .map(\.element)
    }
}
