import Foundation
import Testing
@testable import NetWorthCore

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func day(_ number: Int) -> Date {
    utc.date(from: DateComponents(year: 2026, month: 3, day: number))!
}

/// A close at the US market open time of that day, like Yahoo sends.
private func close(_ number: Int, _ price: Decimal) -> DailyClose {
    DailyClose(date: day(number).addingTimeInterval(13.5 * 3600), close: price)
}

/// Checks rebuilding stock history from trades and past prices.
struct StockHistoryTests {
    @Test func yahooHistoryUndoesLaterSplits() throws {
        // A 2-for-1 split at time 3000: Yahoo shows earlier prices and
        // dividends halved.
        let json = """
        {"chart": {"result": [{
          "timestamp": [1000, 2000, 3000, 4000],
          "indicators": {"quote": [{"close": [50.0, null, 51.0, 52.5]}]},
          "events": {
            "splits": {"3000": {"date": 3000, "numerator": 2, "denominator": 1}},
            "dividends": {"3500": {"date": 3500, "amount": 0.25}, "1500": {"date": 1500, "amount": 0.1}}
          }
        }]}}
        """
        let history = try YahooMarketDataProvider.parsePriceHistory(Data(json.utf8), symbol: "TQQQ")

        #expect(history.closes.map(\.close) == [100, 51, Decimal(string: "52.5")!]) // the null day is skipped
        #expect(history.closes.first?.date == Date(timeIntervalSince1970: 1000))
        // Oldest first; the one before the split is doubled back.
        #expect(history.dividends.map(\.amountPerShare) == [Decimal(string: "0.2")!, Decimal(string: "0.25")!])
    }

    @Test func closePriceUsesLatestBeforeCutoff() {
        let closes = [close(2, 10), close(3, 11), close(5, 13)]

        #expect(StockHistoryBuilder.closePrice(on: day(4), in: closes) == 11)
        #expect(StockHistoryBuilder.closePrice(on: day(6), in: closes) == 13)
        #expect(StockHistoryBuilder.closePrice(on: day(1), in: closes) == 10) // before the first: earliest
        #expect(StockHistoryBuilder.closePrice(on: day(4), in: []) == nil)
    }

    @Test func historyFollowsTradesAndPrices() {
        let stock = StockHolding(name: "Test", ticker: "TST", trades: [
            .buy(10, at: 10, on: day(2)),
            .sell(4, at: 15, on: day(4)),
        ], currentPrice: 20)
        let portfolio = Portfolio(stocks: [stock])
        let closes = ["TST": [close(2, 10), close(3, 12), close(4, 15), close(5, 18)]]

        let points = StockHistoryBuilder.build(portfolio: portfolio, closes: closes, today: day(9), calendar: utc)

        #expect(points.map(\.date) == [day(2), day(3), day(4), day(5), day(9)])
        // Day 3: 10 shares at $12, nothing sold yet.
        #expect(points[1].value == 120)
        #expect(points[1].totalReturn == 20)
        // Day 4: sold 4 at $15 → realized +$20; 6 left at $15.
        #expect(points[2].realizedPnL == 20)
        #expect(points[2].value == 90)
        #expect(points[2].netInvested == 40)
        // Day 5: 6 shares at $18 → unrealized +$48, total +$68.
        #expect(points[3].totalReturn == 68)
        // Today uses the live price ($20): 6 × 20 − 60 + 20 realized.
        #expect(points[4].totalReturn == 80)
        #expect(points[4].totalReturn == portfolio.stockTotalReturn)
    }

    @Test func noHistoryWithoutTrades() {
        let points = StockHistoryBuilder.build(portfolio: Portfolio(), closes: [:], today: day(9), calendar: utc)

        #expect(points.isEmpty)
    }

    @Test func missingPricesFallBackToCurrentPrice() {
        let stock = StockHolding(name: "No data", ticker: "NOPE", shares: 2, averageCost: 10,
                                 currentPrice: 30, boughtOn: day(2))
        let other = ["OTHER": [close(3, 1)]] // gives a trading day, but no NOPE prices

        let points = StockHistoryBuilder.build(portfolio: Portfolio(stocks: [stock]), closes: other,
                                               today: day(9), calendar: utc)

        #expect(points.first?.value == 60)
    }
}
