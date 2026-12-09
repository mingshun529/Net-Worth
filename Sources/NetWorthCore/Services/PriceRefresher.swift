import Foundation

/// What came back from refreshing prices.
public struct PriceRefreshResult: Equatable {
    /// New quotes, by upper-case ticker.
    public var quotes: [String: Quote] = [:]
    /// Tickers that couldn't be updated, with a readable reason.
    public var failures: [String: String] = [:]

    public init(quotes: [String: Quote] = [:], failures: [String: String] = [:]) {
        self.quotes = quotes
        self.failures = failures
    }
}

/// Fetches the latest price for many tickers at once, in parallel.
/// One ticker failing doesn't stop the others.
public struct PriceRefresher {
    private let provider: any MarketDataProvider

    public init(provider: any MarketDataProvider) {
        self.provider = provider
    }

    public func refresh(tickers: Set<String>) async -> PriceRefreshResult {
        await withTaskGroup(of: (String, Result<Quote, Error>).self) { group in
            for ticker in tickers {
                group.addTask {
                    do {
                        return (ticker, .success(try await provider.quote(for: ticker)))
                    } catch {
                        return (ticker, .failure(error))
                    }
                }
            }

            var result = PriceRefreshResult()
            for await (ticker, outcome) in group {
                switch outcome {
                case .success(let quote): result.quotes[ticker] = quote
                case .failure(let error): result.failures[ticker] = error.localizedDescription
                }
            }
            return result
        }
    }
}

/// Prices and "Today" P&L across the portfolio.
extension Portfolio {
    /// Tickers worth refreshing: stocks you still hold that have a ticker.
    public var tickersToRefresh: Set<String> {
        Set(openStocks.map(\.normalizedTicker).filter { !$0.isEmpty })
    }

    /// Updates every stock whose ticker has a new quote.
    public mutating func apply(_ quotes: [String: Quote], fetchedAt date: Date) {
        for index in stocks.indices {
            if let quote = quotes[stocks[index].normalizedTicker] {
                stocks[index].apply(quote, fetchedAt: date)
            }
        }
    }

    /// When prices were last fetched (the most recent stock). Nil if never.
    public var lastPriceUpdate: Date? {
        openStocks.compactMap(\.priceUpdatedAt).max()
    }

    /// True when any stock you hold has a price older than `maxAge` seconds,
    /// or has never been updated (e.g. one you just added).
    public func pricesNeedRefresh(maxAge: TimeInterval, now: Date) -> Bool {
        openStocks.contains { stock in
            guard !stock.normalizedTicker.isEmpty else { return false }
            guard let updated = stock.priceUpdatedAt else { return true }
            return now.timeIntervalSince(updated) >= maxAge
        }
    }

    /// How much the stocks you hold moved since the previous close.
    /// Nil when no stock has a previous close yet.
    public var stockTodayPnL: Decimal? {
        let changes = openStocks.compactMap(\.todayChange)
        return changes.isEmpty ? nil : changes.sum { $0 }
    }

    /// Today's move as a fraction of yesterday's value (0.01 = +1%).
    public var stockTodayPnLPercent: Decimal? {
        guard let today = stockTodayPnL else { return nil }
        let yesterday = openStocks.sum { stock in
            stock.previousClose.map { stock.shares * $0 } ?? 0
        }
        return yesterday > 0 ? today / yesterday : nil
    }
}

extension StockHolding {
    /// Ticker in the form used for lookups: trimmed and upper-case.
    public var normalizedTicker: String {
        ticker.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
}
