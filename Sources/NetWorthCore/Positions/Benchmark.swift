import Foundation

/// An index fund to compare your stock picking with.
public enum Benchmark: String, Codable, CaseIterable, Identifiable, Sendable {
    case sp500
    case nasdaq100

    public var id: String { rawValue }

    /// The fund that tracks the index (prices come from Yahoo).
    public var ticker: String {
        switch self {
        case .sp500: "SPY"
        case .nasdaq100: "QQQ"
        }
    }

    public var title: String {
        switch self {
        case .sp500: "S&P 500"
        case .nasdaq100: "Nasdaq 100"
        }
    }
}

/// What the same money would have done in a benchmark, on one day.
public struct BenchmarkPoint: Identifiable, Equatable, Sendable {
    public let date: Date
    /// Value of the benchmark shares held at that day's close.
    public let value: Decimal
    /// Money put in minus money taken out (the same as yours).
    public let netInvested: Decimal
    /// Dividends received after tax.
    public let dividends: Decimal

    public var id: Date { date }
    /// Value − net invested + dividends: comparable to your total return.
    public var totalReturn: Decimal { value - netInvested + dividends }
}

/// "Same money, same days": replays your buys and sells as if each one had
/// bought or sold the same dollar amount of the benchmark on the same day.
/// Benchmark dividends count after the same tax as yours.
public enum BenchmarkSimulator {
    /// - Parameters:
    ///   - trades: your own buys and sells, any order (dividends are ignored:
    ///     they're return, not money you put in).
    ///   - history: the benchmark's daily closes and dividends, oldest first.
    ///   - days: the start of each day to report, oldest first.
    public static func simulate(
        trades: [Trade],
        history: PriceHistory,
        taxRate: Decimal,
        days: [Date],
        calendar: Calendar = .current
    ) -> [BenchmarkPoint] {
        guard !history.closes.isEmpty else { return [] }
        let flows = trades
            .filter { $0.kind != .dividend && !$0.isAutomatic }
            .sorted { $0.date < $1.date }
        let dividends = history.dividends.sorted { $0.exDate < $1.exDate }

        var shares = Decimal.zero, invested = Decimal.zero, received = Decimal.zero
        var flowIndex = 0, dividendIndex = 0
        var points: [BenchmarkPoint] = []

        for day in days {
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            // Events up to the end of this day, in date order. A dividend
            // pays on shares held before its ex-date, so it goes first on a tie.
            while true {
                let nextFlow = flowIndex < flows.count && flows[flowIndex].date < endOfDay ? flows[flowIndex] : nil
                let nextDividend = dividendIndex < dividends.count && dividends[dividendIndex].exDate < endOfDay
                    ? dividends[dividendIndex] : nil

                if let dividend = nextDividend,
                   nextFlow.map({ calendar.startOfDay(for: dividend.exDate) <= $0.date }) ?? true {
                    if shares > 0 {
                        received += (shares * dividend.amountPerShare * (1 - taxRate)).roundedToCents
                    }
                    dividendIndex += 1
                } else if let flow = nextFlow {
                    let flowEnd = calendar.date(byAdding: .day, value: 1,
                                                to: calendar.startOfDay(for: flow.date)) ?? flow.date
                    if let price = StockHistoryBuilder.closePrice(on: flowEnd, in: history.closes), price > 0 {
                        // Buys put money in (cash flow is negative); sells take it out.
                        let money = -flow.cashFlow
                        shares += money / price
                        invested += money
                    }
                    flowIndex += 1
                } else {
                    break
                }
            }

            guard !flows.isEmpty, flowIndex > 0,
                  let close = StockHistoryBuilder.closePrice(on: endOfDay, in: history.closes) else { continue }
            points.append(BenchmarkPoint(date: day, value: (shares * close).roundedToCents,
                                         netInvested: invested, dividends: received))
        }
        return points
    }
}

extension Portfolio {
    /// The benchmarks switched on (both, until you change it in the app).
    public var effectiveBenchmarks: [Benchmark] {
        comparedBenchmarks ?? Benchmark.allCases
    }

    /// Every buy and sell across all stocks.
    public var stockCashFlowTrades: [Trade] {
        stocks.flatMap(\.trades).filter { $0.kind != .dividend }
    }
}
