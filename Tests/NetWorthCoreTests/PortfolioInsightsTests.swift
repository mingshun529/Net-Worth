import Foundation
import Testing
@testable import NetWorthCore

/// Checks the numbers shown on the Overview screen.
struct PortfolioInsightsTests {
    /// Stocks $6,000 + bonds $2,000 + cash $2,000 = $10,000 assets; debt $1,000.
    private func samplePortfolio() -> Portfolio {
        Portfolio(
            stocks: [
                StockHolding(name: "Apple", ticker: "AAPL", shares: 10, averageCost: 200, currentPrice: 300), // $3,000, +50%
                StockHolding(name: "Index", ticker: "VOO", shares: 5, averageCost: 400, currentPrice: 500),   // $2,500, +25%
                StockHolding(name: "Loser", ticker: "LOS", shares: 10, averageCost: 100, currentPrice: 50),   // $500, −50%
            ],
            bonds: [
                BondHolding(name: "Later", amount: 1000, couponRate: 5, maturityDate: date(2030)),
                BondHolding(name: "Sooner", amount: 1000, couponRate: 5, maturityDate: date(2028)),
            ],
            cashAccounts: [CashAccount(name: "Savings", balance: 2000, interestRate: 5)],
            debts: [Debt(name: "Loan", amountOwed: 1000, interestRate: 12)]
        )
    }

    private func date(_ year: Int) -> Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: 6, day: 1))!
    }

    @Test func allocationIsLargestFirstAndAddsUpToOne() {
        let slices = samplePortfolio().allocation

        #expect(slices.map(\.kind) == [.stock, .bond, .cash])
        #expect(slices.map(\.amount) == [6000, 2000, 2000])
        #expect(slices.map(\.share) == [Decimal(string: "0.6")!, Decimal(string: "0.2")!, Decimal(string: "0.2")!])
        #expect(abs(slices.reduce(Decimal.zero) { $0 + $1.share } - 1) < Decimal(string: "0.000001")!)
    }

    @Test func allocationLeavesOutEmptyKindsAndDebts() {
        let portfolio = Portfolio(
            cashAccounts: [CashAccount(name: "Cash", balance: 100)],
            debts: [Debt(name: "Loan", amountOwed: 50)]
        )

        #expect(portfolio.allocation.map(\.kind) == [.cash])
    }

    @Test func noAllocationWithoutAssets() {
        #expect(Portfolio().allocation.isEmpty)
        #expect(Portfolio().shareOfAssets(100) == nil)
    }

    @Test func shareOfAssets() {
        #expect(samplePortfolio().shareOfAssets(2500) == Decimal(string: "0.25"))
    }

    @Test func largestStocksInOrder() {
        let top = samplePortfolio().largestStocks(limit: 2)

        #expect(top.map(\.ticker) == ["AAPL", "VOO"])
    }

    @Test func holdingSlicesAddUpToOneLargestFirst() {
        let portfolio = samplePortfolio()
        let slices = portfolio.holdingSlices

        #expect(slices.map(\.ticker) == portfolio.largestStocks(limit: 10).map(\.normalizedTicker))
        #expect(abs(slices.reduce(Decimal.zero) { $0 + $1.share } - 1) < Decimal(string: "0.000001")!)
        #expect(slices.first?.stockID == portfolio.largestStocks(limit: 1).first?.id)
        #expect(Portfolio().holdingSlices.isEmpty)
    }

    @Test func bestAndWorstPerformers() {
        let portfolio = samplePortfolio()

        #expect(portfolio.bestPerformingStock?.ticker == "AAPL")
        #expect(portfolio.worstPerformingStock?.ticker == "LOS")
    }

    @Test func performersIgnoreStocksWithoutCost() {
        let portfolio = Portfolio(stocks: [
            StockHolding(name: "Gift", ticker: "GFT", shares: 1, averageCost: 0, currentPrice: 100),
        ])

        #expect(portfolio.bestPerformingStock == nil)
    }

    @Test func interestEarnedPaidAndNet() {
        let portfolio = samplePortfolio()

        // Bonds 5% of 2,000 = 100, cash 5% of 2,000 = 100.
        #expect(portfolio.annualInterestIncome == 200)
        // 12% of 1,000.
        #expect(portfolio.annualDebtInterest == 120)
        #expect(portfolio.netAnnualInterest == 80)
    }

    @Test func upcomingMaturitiesSoonestFirst() {
        let portfolio = samplePortfolio()

        #expect(portfolio.upcomingMaturities(after: date(2027), limit: 5).map(\.name) == ["Sooner", "Later"])
        #expect(portfolio.upcomingMaturities(after: date(2029), limit: 5).map(\.name) == ["Later"])
        #expect(portfolio.upcomingMaturities(after: date(2027), limit: 1).map(\.name) == ["Sooner"])
    }
}

/// Checks the "net worth changed by X since Y" calculation.
struct NetWorthChangeTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func day(_ day: Int, month: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }

    private func history(_ entries: [(Date, Decimal)]) -> NetWorthHistory {
        var history = NetWorthHistory()
        for (date, cash) in entries {
            history.record(Portfolio(cashAccounts: [CashAccount(name: "Cash", balance: cash)]), at: date, calendar: calendar)
        }
        return history
    }

    @Test func noChangeWithOnlyTodaysSnapshot() {
        let history = history([(day(20), 1000)])

        #expect(history.change(to: 1500, overDays: 30, from: day(20), calendar: calendar) == nil)
    }

    @Test func comparesWithOldestWhenHistoryIsShort() {
        let history = history([(day(10), 1000), (day(15), 1200), (day(20), 1500)])

        let change = history.change(to: 1500, overDays: 30, from: day(20), calendar: calendar)

        #expect(change?.amount == 500)
        #expect(change?.since == calendar.startOfDay(for: day(10)))
    }

    @Test func comparesWithSnapshotAboutThirtyDaysAgo() {
        let history = history([
            (day(1, month: 10), 500),
            (day(5, month: 11), 800),   // on or before Nov 20, the latest one: this one
            (day(25, month: 11), 900),
            (day(20), 1500),
        ])

        let change = history.change(to: 1500, overDays: 30, from: day(20), calendar: calendar)

        #expect(change?.amount == 700)
        #expect(change?.since == calendar.startOfDay(for: day(5, month: 11)))
    }

    @Test func dropShowsAsNegative() {
        let history = history([(day(1), 2000), (day(2), 1500)])

        #expect(history.change(to: 1500, overDays: 30, from: day(2), calendar: calendar)?.amount == -500)
    }
}
