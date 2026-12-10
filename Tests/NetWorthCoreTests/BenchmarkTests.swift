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

private func close(_ number: Int, _ price: Decimal) -> DailyClose {
    DailyClose(date: day(number).addingTimeInterval(13.5 * 3600), close: price)
}

private func dec(_ text: String) -> Decimal { Decimal(string: text)! }

/// Checks "same money, same days" comparison with an index fund.
struct BenchmarkTests {
    /// The index: $100 on day 2, $110 on day 3, $120 on day 4, $90 on day 5.
    private let index = PriceHistory(closes: [close(2, 100), close(3, 110), close(4, 120), close(5, 90)])

    @Test func buyingTheSameMoney() {
        // You put in $1,000 on day 2 → 10 index shares.
        let trades: [Trade] = [.buy(5, at: 200, on: day(2))]

        let points = BenchmarkSimulator.simulate(trades: trades, history: index, taxRate: 0,
                                                 days: [day(2), day(3), day(5)], calendar: utc)

        #expect(points.map(\.netInvested) == [1000, 1000, 1000])
        #expect(points.map(\.value) == [1000, 1100, 900])
        #expect(points.map(\.totalReturn) == [0, 100, -100])
    }

    @Test func sellingTakesTheSameMoneyOut() {
        // Buy $1,000 on day 2 (10 shares at $100), sell $600 on day 4
        // (5 shares at $120) → 5 shares left.
        let trades: [Trade] = [.buy(10, at: 100, on: day(2)), .sell(4, at: 150, on: day(4))]

        let points = BenchmarkSimulator.simulate(trades: trades, history: index, taxRate: 0,
                                                 days: [day(4), day(5)], calendar: utc)

        #expect(points[0].netInvested == 400)
        #expect(points[0].value == 600)     // 5 × $120
        #expect(points[0].totalReturn == 200) // index went +20%
        #expect(points[1].value == 450)     // 5 × $90
        #expect(points[1].totalReturn == 50)
    }

    @Test func feesAreInvestedToo() {
        var buy = Trade.buy(10, at: 100, on: day(2))
        buy.fee = 10 // you paid $1,010 in total

        let points = BenchmarkSimulator.simulate(trades: [buy], history: index, taxRate: 0,
                                                 days: [day(3)], calendar: utc)

        #expect(points[0].netInvested == 1010)
        #expect(points[0].value == 1111) // 10.1 shares × $110
    }

    @Test func dividendsAfterTaxOnSharesHeld() {
        var history = index
        history.dividends = [
            DividendEvent(exDate: day(1), amountPerShare: 5),   // before any shares
            DividendEvent(exDate: day(3), amountPerShare: 2),   // 10 shares → $20, $14 after 30%
        ]
        let trades: [Trade] = [.buy(10, at: 100, on: day(2))]

        let points = BenchmarkSimulator.simulate(trades: trades, history: history, taxRate: dec("0.3"),
                                                 days: [day(2), day(3)], calendar: utc)

        #expect(points.map(\.dividends) == [0, 14])
        #expect(points[1].totalReturn == 114)
    }

    @Test func dividendTradesAndDaysBeforeFirstTradeAreIgnored() {
        let trades: [Trade] = [.buy(10, at: 100, on: day(3)), .dividend(50, on: day(4))]

        let points = BenchmarkSimulator.simulate(trades: trades, history: index, taxRate: 0,
                                                 days: [day(2), day(3), day(4)], calendar: utc)

        #expect(points.map(\.date) == [day(3), day(4)])
        #expect(points[1].netInvested == 1000)
    }

    @Test func noPricesNoPoints() {
        let points = BenchmarkSimulator.simulate(trades: [.buy(1, at: 1, on: day(2))], history: PriceHistory(),
                                                 taxRate: 0, days: [day(2)], calendar: utc)
        #expect(points.isEmpty)
    }

    @Test func bothBenchmarksOnByDefault() throws {
        var portfolio = Portfolio()
        #expect(portfolio.effectiveBenchmarks == [.sp500, .nasdaq100])

        portfolio.comparedBenchmarks = [.nasdaq100]
        let data = try JSONEncoder().encode(portfolio)
        let loaded = try JSONDecoder().decode(Portfolio.self, from: data)
        #expect(loaded.effectiveBenchmarks == [.nasdaq100])
        #expect(Benchmark.sp500.ticker == "SPY")
    }
}
