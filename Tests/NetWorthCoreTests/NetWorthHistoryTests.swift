import Foundation
import Testing
@testable import NetWorthCore

/// Checks that daily snapshots are recorded correctly.
struct NetWorthHistoryTests {
    /// A fixed UTC calendar, so results don't depend on the Mac's time zone.
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func portfolio(cash: Decimal, debt: Decimal = 0) -> Portfolio {
        Portfolio(
            stocks: [StockHolding(name: "Apple", ticker: "AAPL", shares: 2, averageCost: 100, currentPrice: 150)],
            cashAccounts: [CashAccount(name: "Savings", balance: cash)],
            debts: debt > 0 ? [Debt(name: "Loan", amountOwed: debt)] : []
        )
    }

    @Test func recordsTotals() throws {
        var history = NetWorthHistory()
        history.record(portfolio(cash: 1000, debt: 200), at: date(1), calendar: calendar)

        let snapshot = try #require(history.latest)
        #expect(snapshot.date == calendar.startOfDay(for: date(1)))
        #expect(snapshot.totalAssets == 1300)
        #expect(snapshot.totalDebts == 200)
        #expect(snapshot.netWorth == 1100)
        #expect(snapshot.stockValue == 300)
        #expect(snapshot.stockUnrealizedPnL == 100)
    }

    @Test func sameDayReplacesSnapshot() {
        var history = NetWorthHistory()
        history.record(portfolio(cash: 1000), at: date(1, hour: 9), calendar: calendar)
        history.record(portfolio(cash: 5000), at: date(1, hour: 18), calendar: calendar)

        #expect(history.snapshots.count == 1)
        #expect(history.latest?.totalAssets == 5300)
    }

    @Test func newDayAddsSnapshot() {
        var history = NetWorthHistory()
        history.record(portfolio(cash: 1000), at: date(1), calendar: calendar)
        history.record(portfolio(cash: 2000), at: date(2), calendar: calendar)

        #expect(history.snapshots.count == 2)
        #expect(history.first?.totalAssets == 1300)
        #expect(history.latest?.totalAssets == 2300)
    }

    @Test func staysInDateOrder() {
        var history = NetWorthHistory()
        history.record(portfolio(cash: 3000), at: date(3), calendar: calendar)
        history.record(portfolio(cash: 1000), at: date(1), calendar: calendar)
        history.record(portfolio(cash: 2000), at: date(2), calendar: calendar)

        #expect(history.snapshots.map(\.totalAssets) == [1300, 2300, 3300])
    }
}
