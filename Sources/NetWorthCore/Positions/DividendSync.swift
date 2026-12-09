import Foundation

/// A dividend you qualified for that hasn't been paid yet.
public struct UpcomingDividend: Identifiable, Equatable {
    public let ticker: String
    public let exDate: Date
    public let shares: Decimal
    public let amountPerShare: Decimal
    /// Before tax.
    public let grossAmount: Decimal
    /// After tax: what you should receive.
    public let netAmount: Decimal

    public var id: String { "\(ticker)|\(exDate.timeIntervalSince1970)" }
}

/// Works out the dividends you received from each stock's dividend history
/// and the shares you held, and keeps them as automatic Dividend trades.
public enum DividendSync {
    /// Days after the ex-dividend date before a dividend counts as paid.
    /// Brokers usually pay 2–4 weeks after the ex-date.
    public static let paymentDelayDays = 30

    /// The automatic dividends a stock should have, and the ones still to be paid.
    public static func dividends(
        for stock: StockHolding,
        events: [DividendEvent],
        taxRate: Decimal,
        asOf now: Date,
        calendar: Calendar = .current
    ) -> (paid: [Trade], upcoming: [UpcomingDividend]) {
        // Only your own trades decide how many shares you held.
        let ownTrades = stock.trades.filter { !$0.isAutomatic }
        var paid: [Trade] = []
        var upcoming: [UpcomingDividend] = []

        for event in events where event.amountPerShare > 0 && event.exDate <= now {
            let exDay = calendar.startOfDay(for: event.exDate)
            // You get the dividend for shares owned before the ex-dividend day.
            let held = PositionCalculator.summarize(ownTrades.filter { $0.date < exDay }, method: .fifo).shares
            guard held > 0 else { continue }

            let gross = (held * event.amountPerShare).roundedToCents
            let tax = (gross * taxRate).roundedToCents
            let paidOn = calendar.date(byAdding: .day, value: paymentDelayDays, to: exDay) ?? exDay

            if now < paidOn {
                upcoming.append(UpcomingDividend(
                    ticker: stock.normalizedTicker, exDate: exDay, shares: held,
                    amountPerShare: event.amountPerShare, grossAmount: gross, netAmount: gross - tax
                ))
            } else if gross > 0 {
                paid.append(Trade(
                    kind: .dividend,
                    date: exDay,
                    amount: gross,
                    fee: tax,
                    note: "Auto: $\(event.amountPerShare) × \(held) shares, ex-date \(exDay.formatted(date: .abbreviated, time: .omitted))",
                    autoKey: key(stock.normalizedTicker, exDay)
                ))
            }
        }
        return (paid, upcoming)
    }

    /// Replaces a stock's automatic dividends with `paid`, keeping your own
    /// trades untouched and reusing ids so the same dividend keeps its id.
    public static func apply(_ paid: [Trade], to stock: inout StockHolding) {
        let existing = Dictionary(
            stock.trades.compactMap { trade in trade.autoKey.map { ($0, trade.id) } },
            uniquingKeysWith: { first, _ in first }
        )
        var trades = stock.trades.filter { !$0.isAutomatic }
        for var dividend in paid {
            if let key = dividend.autoKey, let id = existing[key] {
                dividend.id = id
            }
            trades.append(dividend)
        }
        stock.trades = trades
    }

    static func key(_ ticker: String, _ exDay: Date) -> String {
        "\(ticker)|\(ISO8601DateFormatter().string(from: exDay))"
    }
}

extension Portfolio {
    /// Updates every stock's automatic dividends from the dividend history.
    /// Stocks without loaded history are left as they are.
    /// Returns the dividends that are still to be paid, soonest first.
    @discardableResult
    public mutating func syncDividends(
        events: [String: [DividendEvent]],
        asOf now: Date,
        calendar: Calendar = .current
    ) -> [UpcomingDividend] {
        var upcoming: [UpcomingDividend] = []
        for index in stocks.indices {
            guard let history = events[stocks[index].normalizedTicker] else { continue }
            let result = DividendSync.dividends(
                for: stocks[index], events: history, taxRate: effectiveDividendTaxRate,
                asOf: now, calendar: calendar
            )
            DividendSync.apply(result.paid, to: &stocks[index])
            upcoming += result.upcoming
        }
        return upcoming.sorted { $0.exDate < $1.exDate }
    }

    /// Dividend tax withheld so far (from dividends recorded as trades).
    public var stockDividendTax: Decimal {
        stocks.flatMap(\.trades).filter { $0.kind == .dividend }.sum { $0.fee }
    }

    /// Dividends received after tax in one calendar year.
    public func stockDividends(inYear year: Int, calendar: Calendar = .current) -> Decimal {
        stocks.flatMap(\.trades)
            .filter { $0.kind == .dividend && calendar.component(.year, from: $0.date) == year }
            .sum { $0.amount - $0.fee }
    }
}

extension Decimal {
    /// Rounded to whole cents, like a broker pays.
    var roundedToCents: Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, 2, .plain)
        return result
    }
}
