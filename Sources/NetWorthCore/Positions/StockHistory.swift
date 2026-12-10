import Foundation

/// Your stocks on one past day, rebuilt from your trades and that day's
/// closing prices. Used for the P&L curve and the stocks value curve.
public struct StockHistoryPoint: Identifiable, Equatable {
    /// The start of the day.
    public let date: Date
    /// Market value of the shares held at that day's close.
    public let value: Decimal
    /// What the shares held that day cost.
    public let costBasis: Decimal
    /// Profit from sales made up to that day.
    public let realizedPnL: Decimal
    public let dividends: Decimal
    /// Money put in minus money taken out, up to that day.
    public let netInvested: Decimal

    public var id: Date { date }
    public var unrealizedPnL: Decimal { value - costBasis }
    /// Realized + unrealized + dividends, as of that day.
    public var totalReturn: Decimal { realizedPnL + unrealizedPnL + dividends }

    public init(date: Date, value: Decimal, costBasis: Decimal, realizedPnL: Decimal,
                dividends: Decimal, netInvested: Decimal) {
        self.date = date
        self.value = value
        self.costBasis = costBasis
        self.realizedPnL = realizedPnL
        self.dividends = dividends
        self.netInvested = netInvested
    }

    /// Today's point, from the live portfolio (current prices).
    public init(current portfolio: Portfolio, day: Date) {
        self.init(
            date: day,
            value: portfolio.total(of: .stock),
            costBasis: portfolio.stockCostBasis,
            realizedPnL: portfolio.stockRealizedPnL,
            dividends: portfolio.stockDividends,
            netInvested: portfolio.stockNetInvested
        )
    }
}

/// Replays your trades day by day against past closing prices.
public enum StockHistoryBuilder {
    /// - Parameters:
    ///   - closes: daily closes by upper-case ticker, oldest first.
    ///   - today: the live portfolio's numbers replace (or add) the last day,
    ///     so the curve ends at the same figures as the rest of the app.
    public static func build(
        portfolio: Portfolio,
        closes: [String: [DailyClose]],
        today: Date,
        calendar: Calendar = .current
    ) -> [StockHistoryPoint] {
        let stocks = portfolio.stocks.filter { !$0.trades.isEmpty }
        guard let firstTrade = stocks.flatMap(\.trades).map(\.date).min() else { return [] }
        let start = calendar.startOfDay(for: firstTrade)
        let todayStart = calendar.startOfDay(for: today)

        // Every trading day any of the stocks has a price for, from the first trade.
        let tradingDays = Set(
            closes.values.flatMap { $0 }
                .map { calendar.startOfDay(for: $0.date) }
                .filter { $0 >= start && $0 < todayStart }
        ).sorted()

        var points: [StockHistoryPoint] = tradingDays.map { day in
            point(on: day, stocks: stocks, closes: closes,
                  method: portfolio.costBasisMethod, calendar: calendar)
        }
        points.append(StockHistoryPoint(current: portfolio, day: todayStart))
        return points
    }

    /// Adds up every stock as of the end of `day`.
    static func point(
        on day: Date,
        stocks: [StockHolding],
        closes: [String: [DailyClose]],
        method: CostBasisMethod,
        calendar: Calendar
    ) -> StockHistoryPoint {
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        var value = Decimal.zero, cost = Decimal.zero, realized = Decimal.zero
        var dividends = Decimal.zero, invested = Decimal.zero

        for stock in stocks {
            let trades = stock.trades.filter { $0.date < endOfDay }
            guard !trades.isEmpty else { continue }
            let position = PositionCalculator.summarize(trades, method: method)
            let price = closePrice(on: endOfDay, in: closes[stock.normalizedTicker] ?? [])
                ?? stock.currentPrice

            value += position.shares * price
            cost += position.costBasis
            realized += position.realizedPnL
            dividends += position.dividends
            invested += position.netInvested
        }

        return StockHistoryPoint(date: day, value: value, costBasis: cost, realizedPnL: realized,
                                 dividends: dividends, netInvested: invested)
    }

    /// The latest close before `cutoff`. Before the first known close, the
    /// earliest close is used. Nil when there are no closes at all.
    static func closePrice(on cutoff: Date, in closes: [DailyClose]) -> Decimal? {
        guard let first = closes.first else { return nil }
        // Closes are oldest first: find the last one before the cutoff.
        var low = 0, high = closes.count - 1, found: Int?
        while low <= high {
            let mid = (low + high) / 2
            if closes[mid].date < cutoff {
                found = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return found.map { closes[$0].close } ?? first.close
    }
}

/// Loads past prices for every stock you've traded and rebuilds the history.
public struct StockHistoryLoader {
    private let provider: any MarketDataProvider

    public init(provider: any MarketDataProvider) {
        self.provider = provider
    }

    /// Fetches past prices and dividends for every traded ticker (in
    /// parallel), from the first trade until `today`. Tickers that fail are
    /// listed in `failures`.
    /// `extraTickers` (like SPY for comparing) are loaded over the same dates.
    public func loadHistories(for portfolio: Portfolio, extraTickers: Set<String> = [], today: Date)
        async -> (histories: [String: PriceHistory], failures: [String: String])
    {
        let stocks = portfolio.stocks.filter { !$0.trades.isEmpty && !$0.normalizedTicker.isEmpty }
        guard let firstTrade = stocks.flatMap(\.trades).map(\.date).min() else { return ([:], [:]) }
        let start = Calendar.current.date(byAdding: .day, value: -7, to: firstTrade) ?? firstTrade
        let tickers = Set(stocks.map(\.normalizedTicker)).union(extraTickers)

        return await withTaskGroup(of: (String, Result<PriceHistory, Error>).self) { group in
            for ticker in tickers {
                group.addTask {
                    do {
                        return (ticker, .success(try await provider.priceHistory(for: ticker, from: start, to: today)))
                    } catch {
                        return (ticker, .failure(error))
                    }
                }
            }
            var histories: [String: PriceHistory] = [:]
            var failures: [String: String] = [:]
            for await (ticker, outcome) in group {
                switch outcome {
                case .success(let history): histories[ticker] = history
                case .failure(let error): failures[ticker] = error.localizedDescription
                }
            }
            return (histories, failures)
        }
    }
}
