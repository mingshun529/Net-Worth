import Foundation
import Testing
@testable import NetWorthCore

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func date(_ month: Int, _ day: Int, year: Int = 2026) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day))!
}

private func dec(_ text: String) -> Decimal { Decimal(string: text)! }

/// Checks automatic dividends: shares held, 30% tax, paid vs coming soon.
struct DividendTests {
    /// Bought 10 on Jan 5, 10 more on Mar 2, sold 5 on Apr 20.
    private func stock() -> StockHolding {
        StockHolding(name: "Test", ticker: "TST", trades: [
            .buy(10, at: 100, on: date(1, 5)),
            .buy(10, at: 100, on: date(3, 2)),
            .sell(5, at: 120, on: date(4, 20)),
        ], currentPrice: 110)
    }

    private let events = [
        DividendEvent(exDate: date(1, 1), amountPerShare: 1),         // before you owned it
        DividendEvent(exDate: date(2, 10), amountPerShare: dec("0.5")), // 10 shares
        DividendEvent(exDate: date(5, 10), amountPerShare: dec("0.5")), // 15 shares
        DividendEvent(exDate: date(6, 20), amountPerShare: dec("0.5")), // 15 shares, not paid yet on Jul 1
    ]

    @Test func paidDividendsUseSharesHeldBeforeExDate() {
        let result = DividendSync.dividends(for: stock(), events: events, taxRate: dec("0.3"),
                                            asOf: date(7, 1), calendar: utc)

        #expect(result.paid.map(\.amount) == [5, dec("7.5")])
        #expect(result.paid.map(\.fee) == [dec("1.5"), dec("2.25")])      // 30% tax
        #expect(result.paid.map(\.cashFlow) == [dec("3.5"), dec("5.25")])  // after tax
        #expect(result.paid.allSatisfy(\.isAutomatic))
        #expect(result.paid[0].date == date(2, 10))
    }

    @Test func recentDividendsAreComingSoon() {
        let result = DividendSync.dividends(for: stock(), events: events, taxRate: dec("0.3"),
                                            asOf: date(7, 1), calendar: utc)

        #expect(result.upcoming.count == 1)
        #expect(result.upcoming[0].shares == 15)
        #expect(result.upcoming[0].grossAmount == dec("7.5"))
        #expect(result.upcoming[0].netAmount == dec("5.25"))

        // 30 days after the ex-date it counts as paid.
        let later = DividendSync.dividends(for: stock(), events: events, taxRate: dec("0.3"),
                                           asOf: date(7, 21), calendar: utc)
        #expect(later.paid.count == 3)
        #expect(later.upcoming.isEmpty)
    }

    @Test func syncKeepsOwnTradesAndDoesNotDuplicate() {
        var portfolio = Portfolio(stocks: [stock()])
        portfolio.stocks[0].trades.append(.dividend(1, on: date(3, 1), note: "my own"))
        let tickerEvents = ["TST": events]

        portfolio.syncDividends(events: tickerEvents, asOf: date(7, 1), calendar: utc)
        let firstIDs = portfolio.stocks[0].trades.filter(\.isAutomatic).map(\.id)
        portfolio.syncDividends(events: tickerEvents, asOf: date(7, 1), calendar: utc)

        let trades = portfolio.stocks[0].trades
        #expect(trades.filter(\.isAutomatic).count == 2)
        #expect(trades.filter(\.isAutomatic).map(\.id) == firstIDs) // same ids, no duplicates
        #expect(trades.contains { $0.note == "my own" })
        #expect(portfolio.stockDividends == 1 + dec("3.5") + dec("5.25"))
        #expect(portfolio.stockDividendTax == dec("3.75"))
    }

    @Test func dividendsFollowTradeChanges() {
        var portfolio = Portfolio(stocks: [stock()])
        portfolio.syncDividends(events: ["TST": events], asOf: date(7, 1), calendar: utc)

        // Remove the March buy: the May dividend now applies to 5 shares.
        portfolio.stocks[0].trades.removeAll { $0.kind == .buy && $0.date == date(3, 2) }
        portfolio.syncDividends(events: ["TST": events], asOf: date(7, 1), calendar: utc)

        #expect(portfolio.stocks[0].trades.filter(\.isAutomatic).map(\.amount) == [5, dec("2.5")])
    }

    @Test func taxRateSettingIsUsed() {
        var portfolio = Portfolio(stocks: [stock()])
        #expect(portfolio.effectiveDividendTaxRate == dec("0.3")) // default

        portfolio.dividendTaxRate = 0
        portfolio.syncDividends(events: ["TST": events], asOf: date(7, 1), calendar: utc)

        #expect(portfolio.stockDividendTax == 0)
        #expect(portfolio.stockDividends == dec("12.5"))
    }

    @Test func dividendsByYear() {
        var portfolio = Portfolio(stocks: [stock()])
        portfolio.syncDividends(events: ["TST": events], asOf: date(7, 1), calendar: utc)

        #expect(portfolio.stockDividends(inYear: 2026, calendar: utc) == dec("8.75"))
        #expect(portfolio.stockDividends(inYear: 2025, calendar: utc) == 0)
    }

    @Test func automaticDividendsDoNotChangeShares() {
        var portfolio = Portfolio(stocks: [stock()])
        portfolio.syncDividends(events: ["TST": events], asOf: date(7, 1), calendar: utc)

        #expect(portfolio.stocks[0].shares == 15)
        #expect(portfolio.position(of: portfolio.stocks[0]).dividends == dec("8.75"))
    }

    @Test func filesWithoutTheNewFieldsStillLoad() throws {
        let json = """
        {"stocks": [], "bonds": [], "cashAccounts": [], "debts": [], "costBasisMethod": "fifo"}
        """
        let portfolio = try JSONDecoder().decode(Portfolio.self, from: Data(json.utf8))

        #expect(portfolio.dividendTaxRate == nil)
        #expect(portfolio.effectiveDividendTaxRate == dec("0.3"))
    }
}
