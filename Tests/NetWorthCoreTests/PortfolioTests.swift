import Foundation
import Testing
@testable import NetWorthCore

/// Checks totals, net worth and adding/removing items.
struct PortfolioTests {
    /// Stocks $1,250 (cost $1,000) + bond $5,000 + cash $2,000 − debt $3,000.
    private func samplePortfolio() -> Portfolio {
        Portfolio(
            stocks: [StockHolding(name: "Apple", ticker: "AAPL", shares: 10, averageCost: 100, currentPrice: 125)],
            bonds: [BondHolding(name: "Treasury", amount: 5000, couponRate: 4)],
            cashAccounts: [CashAccount(name: "Savings", balance: 2000, interestRate: 5)],
            debts: [Debt(name: "Car loan", amountOwed: 3000, interestRate: 6)]
        )
    }

    @Test func totalsBySectionAndKind() {
        let portfolio = samplePortfolio()

        #expect(portfolio.total(of: .stock) == 1250)
        #expect(portfolio.total(of: .bond) == 5000)
        #expect(portfolio.total(in: .investments) == 6250)
        #expect(portfolio.total(in: .cash) == 2000)
        #expect(portfolio.total(in: .debts) == 3000)
    }

    @Test func netWorthSubtractsDebts() {
        let portfolio = samplePortfolio()

        #expect(portfolio.totalAssets == 8250)
        #expect(portfolio.totalDebts == 3000)
        #expect(portfolio.netWorth == 5250)
    }

    @Test func stockProfitAcrossHoldings() {
        var portfolio = samplePortfolio()
        portfolio.upsert(StockHolding(name: "Loser", ticker: "LOS", shares: 10, averageCost: 10, currentPrice: 5))

        #expect(portfolio.stockCostBasis == 1100)
        #expect(portfolio.stockUnrealizedPnL == 200) // +250 and −50
    }

    @Test func yearlyInterestFromBondsAndCash() {
        // 4% of 5,000 = 200, plus 5% of 2,000 = 100.
        #expect(samplePortfolio().annualInterestIncome == 300)
    }

    @Test func upsertAddsThenUpdates() {
        var portfolio = Portfolio()
        var account = CashAccount(name: "Checking", balance: 100)

        portfolio.upsert(account)
        #expect(portfolio.cashAccounts.count == 1)

        account.balance = 250
        portfolio.upsert(account)
        #expect(portfolio.cashAccounts.count == 1)
        #expect(portfolio.total(of: ItemKind.cash) == 250)
    }

    @Test func removeById() {
        var portfolio = samplePortfolio()
        let debtID = portfolio.debts[0].id

        portfolio.remove(ids: [debtID])

        #expect(portfolio.debts.isEmpty)
        #expect(portfolio.contains(id: debtID) == false)
        #expect(portfolio.netWorth == 8250)
    }

    @Test func emptyPortfolio() {
        let portfolio = Portfolio()

        #expect(portfolio.isEmpty)
        #expect(portfolio.netWorth == 0)
        #expect(portfolio.stockUnrealizedPnLPercent == nil)
    }

    @Test func survivesSavingAndLoading() throws {
        let original = samplePortfolio()
        let data = try JSONEncoder().encode(original)
        let loaded = try JSONDecoder().decode(Portfolio.self, from: data)

        #expect(loaded == original)
    }
}
