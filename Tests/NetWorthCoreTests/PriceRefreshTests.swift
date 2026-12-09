import Foundation
import Testing
@testable import NetWorthCore

/// A pretend price service with fixed answers, so tests don't need the internet.
private final class FakeMarketData: MarketDataProvider, @unchecked Sendable {
    let quotes: [String: Quote]
    private(set) var requested: [String] = []
    private let lock = NSLock()

    init(_ quotes: [String: Quote]) {
        self.quotes = quotes
    }

    func search(_ query: String) async throws -> [SecuritySearchResult] { [] }

    func priceHistory(for symbol: String, from start: Date, to end: Date) async throws -> PriceHistory { PriceHistory() }

    func quote(for symbol: String) async throws -> Quote {
        lock.withLock { requested.append(symbol) }
        guard let quote = quotes[symbol] else { throw MarketDataError.symbolNotFound(symbol) }
        return quote
    }
}

private func quote(_ symbol: String, price: Decimal, previousClose: Decimal?) -> Quote {
    Quote(symbol: symbol, price: price, previousClose: previousClose, currency: "USD", marketTime: nil)
}

private let fetchTime = Date(timeIntervalSince1970: 1_800_000_000)

/// Checks refreshing prices and "Today" P&L.
struct PriceRefreshTests {
    private func portfolio() -> Portfolio {
        Portfolio(stocks: [
            StockHolding(name: "Apple", ticker: "aapl ", shares: 10, averageCost: 100, currentPrice: 100),
            StockHolding(name: "Nvidia", ticker: "NVDA", shares: 2, averageCost: 50, currentPrice: 50),
            StockHolding(name: "Sold", ticker: "OLD", trades: [
                .buy(1, at: 10, on: fetchTime), .sell(1, at: 12, on: fetchTime),
            ], currentPrice: 10),
        ])
    }

    @Test func onlyHeldStocksAreRefreshed() {
        #expect(portfolio().tickersToRefresh == ["AAPL", "NVDA"])
    }

    @Test func refreshKeepsGoodQuotesAndReportsFailures() async {
        let market = FakeMarketData(["AAPL": quote("AAPL", price: 110, previousClose: 105)])
        let result = await PriceRefresher(provider: market).refresh(tickers: ["AAPL", "NVDA"])

        #expect(result.quotes.keys.sorted() == ["AAPL"])
        #expect(result.failures.keys.sorted() == ["NVDA"])
        #expect(market.requested.sorted() == ["AAPL", "NVDA"])
    }

    @Test func applyingQuotesUpdatesPricesAndTime() {
        var portfolio = portfolio()
        portfolio.apply(["AAPL": quote("AAPL", price: 110, previousClose: 105)], fetchedAt: fetchTime)
        let apple = portfolio.stocks[0]

        #expect(apple.currentPrice == 110)
        #expect(apple.previousClose == 105)
        #expect(apple.priceUpdatedAt == fetchTime)
        #expect(portfolio.stocks[1].priceUpdatedAt == nil) // NVDA had no quote
        #expect(portfolio.lastPriceUpdate == fetchTime)
    }

    @Test func todayChangePerStockAndInTotal() {
        var portfolio = portfolio()
        portfolio.apply([
            "AAPL": quote("AAPL", price: 110, previousClose: 100),  // 10 shares × +$10
            "NVDA": quote("NVDA", price: 45, previousClose: 50),    // 2 shares × −$5
        ], fetchedAt: fetchTime)

        #expect(portfolio.stocks[0].todayChange == 100)
        #expect(portfolio.stocks[0].todayChangePercent == Decimal(string: "0.1"))
        #expect(portfolio.stocks[1].todayChange == -10)
        #expect(portfolio.stockTodayPnL == 90)
        // Yesterday's value: 10 × 100 + 2 × 50 = 1,100.
        #expect(portfolio.stockTodayPnLPercent == Decimal(90) / Decimal(1100))
    }

    @Test func newStockWithoutPriceTriggersRefresh() {
        var portfolio = portfolio()
        let fresh = fetchTime.addingTimeInterval(60)
        portfolio.apply(["AAPL": quote("AAPL", price: 110, previousClose: 100)], fetchedAt: fetchTime)

        // NVDA has never been updated, even though AAPL was just now.
        #expect(portfolio.pricesNeedRefresh(maxAge: 900, now: fresh))

        portfolio.apply(["NVDA": quote("NVDA", price: 45, previousClose: 50)], fetchedAt: fetchTime)
        #expect(portfolio.pricesNeedRefresh(maxAge: 900, now: fresh) == false)
        #expect(portfolio.pricesNeedRefresh(maxAge: 900, now: fetchTime.addingTimeInterval(901)))
    }

    @Test func noTodayChangeBeforeFirstRefresh() {
        #expect(portfolio().stockTodayPnL == nil)
        #expect(portfolio().stocks[0].todayChange == nil)
    }

    @Test func filesWithoutPriceFieldsStillLoad() throws {
        // A stock saved before Step 8 has no previousClose or priceUpdatedAt.
        let json = """
        {"id": "11111111-1111-1111-1111-111111111111", "name": "Apple", "ticker": "AAPL",
         "assetType": "stock", "trades": [], "currentPrice": 100}
        """
        let stock = try JSONDecoder().decode(StockHolding.self, from: Data(json.utf8))

        #expect(stock.previousClose == nil)
        #expect(stock.priceUpdatedAt == nil)
    }
}
