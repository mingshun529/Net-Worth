import Foundation
import Testing
@testable import NetWorthCore

/// Checks the math for a single stock position.
struct StockHoldingTests {
    @Test func valueCostAndProfit() {
        let apple = StockHolding(name: "Apple", ticker: "AAPL", shares: 10, averageCost: 100, currentPrice: 125)

        #expect(apple.value == 1250)
        #expect(apple.costBasis == 1000)
        #expect(apple.unrealizedPnL == 250)
        #expect(apple.unrealizedPnLPercent == Decimal(string: "0.25"))
    }

    @Test func loss() {
        let stock = StockHolding(name: "Test", ticker: "TST", shares: 4, averageCost: 50, currentPrice: 40)

        #expect(stock.unrealizedPnL == -40)
        #expect(stock.unrealizedPnLPercent == Decimal(string: "-0.2"))
    }

    @Test func noPercentWhenCostIsZero() {
        let gift = StockHolding(name: "Gift", ticker: "GFT", shares: 5, averageCost: 0, currentPrice: 10)

        #expect(gift.unrealizedPnLPercent == nil)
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
