import Foundation
import Testing
@testable import NetWorthCore

/// Checks the math for a single stock position.
struct StockHoldingTests {
    @Test func valueCostAndProfit() {
        let apple = StockHolding(name: "Apple", ticker: "AAPL", shares: 10, averageCost: 100, currentPrice: 125)
        let position = apple.position(.fifo)

        #expect(apple.shares == 10)
        #expect(apple.value == 1250)
        #expect(position.costBasis == 1000)
        #expect(position.unrealizedPnL(at: 125) == 250)
        #expect(position.unrealizedPnLPercent(at: 125) == Decimal(string: "0.25"))
    }

    @Test func loss() {
        let stock = StockHolding(name: "Test", ticker: "TST", shares: 4, averageCost: 50, currentPrice: 40)
        let position = stock.position(.fifo)

        #expect(position.unrealizedPnL(at: 40) == -40)
        #expect(position.unrealizedPnLPercent(at: 40) == Decimal(string: "-0.2"))
    }

    @Test func noPercentWhenCostIsZero() {
        let gift = StockHolding(name: "Gift", ticker: "GFT", shares: 5, averageCost: 0, currentPrice: 10)

        #expect(gift.position(.fifo).unrealizedPnLPercent(at: 10) == nil)
    }

    @Test func fractionalSharesStayExact() {
        // Decimal keeps money exact. With Double, 0.1 + 0.2 isn't exactly 0.3.
        let shares = Decimal(string: "0.1")! + Decimal(string: "0.2")!
        let stock = StockHolding(name: "Fraction", ticker: "FRC", shares: shares, averageCost: 0, currentPrice: 10)

        #expect(stock.value == 3)
    }

    @Test func normalizedTrimsAndUppercases() {
        let messy = StockHolding(name: "  Apple ", ticker: " aapl ", shares: 1, averageCost: 1, currentPrice: 1)
        let clean = messy.normalized()

        #expect(clean.name == "Apple")
        #expect(clean.ticker == "AAPL")
    }

    @Test func blankItemIsNotValid() {
        #expect(StockHolding().isValid == false)
    }
}
