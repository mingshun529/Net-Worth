import Foundation
import Testing
@testable import NetWorthCore

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func day(_ text: String) -> Date {
    let parts = text.split(separator: "-").map { Int($0)! }
    return utc.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))!
}

private func dec(_ text: String) -> Decimal { Decimal(string: text)! }

extension Decimal {
    /// Rounds to `scale` decimal places, for comparing with broker numbers.
    func rounded(_ scale: Int) -> Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, scale, .plain)
        return result
    }
}

/// The real NVDA trade history from the broker screenshots. The expected
/// numbers come from the broker app (FIFO) and a hand calculation (average).
struct NVDAPositionTests {
    static let trades: [Trade] = [
        .buy(dec("8.2"), at: dec("112.171"), on: day("2025-05-11")),
        .buy(3, at: dec("95.849"), on: day("2025-05-11")),
        .buy(dec("0.413"), at: 108, on: day("2025-10-29")),
        .sell(4, at: dec("200.85"), on: day("2026-04-17")),
        .sell(1, at: dec("228.35"), on: day("2026-05-18")),
        .sell(3, at: dec("210.92"), on: day("2026-05-28")),
        .buy(dec("1.1"), at: dec("178.94"), on: day("2026-11-09")),
        .buy(2, at: dec("178.94"), on: day("2026-11-09")),
        .buy(dec("1.9412"), at: dec("178.94"), on: day("2026-11-09")),
        .buy(dec("1.4876"), at: dec("178.94"), on: day("2026-11-09")),
        .buy(dec("1.75217"), at: dec("179.38"), on: day("2026-11-09")),
        .buy(1, at: dec("129.18"), on: day("2026-11-21")),
        .buy(3, at: dec("129.93"), on: day("2026-11-21")),
        .buy(1, at: dec("139.59"), on: day("2026-12-05")),
        .buy(4, at: dec("129.30"), on: day("2026-12-08")),
    ]
    static let price = dec("129.86")

    @Test func fifoMatchesBroker() throws {
        let position = PositionCalculator.summarize(Self.trades, method: .fifo)

        #expect(position.shares == dec("20.89397"))
        #expect(try #require(position.averageCost).rounded(4) == dec("144.2001")) // broker: 144.200117
        #expect(position.realizedPnL.rounded(2) == dec("767.14"))
        #expect(position.unrealizedPnL(at: Self.price).rounded(2) == dec("-299.62"))
        #expect(position.netInvested.rounded(2) == dec("2245.77"))                // broker: 2,245.78
        #expect(position.problems.isEmpty)
    }

    @Test func averageCostMethod() throws {
        let position = PositionCalculator.summarize(Self.trades, method: .average)

        #expect(position.shares == dec("20.89397"))
        #expect(try #require(position.averageCost).rounded(4) == dec("145.8713"))
        #expect(position.realizedPnL.rounded(2) == dec("802.06"))
        #expect(position.unrealizedPnL(at: Self.price).rounded(2) == dec("-334.54"))
    }

    @Test func totalReturnIsTheSameEitherWay() {
        let fifo = PositionCalculator.summarize(Self.trades, method: .fifo)
        let average = PositionCalculator.summarize(Self.trades, method: .average)

        // Broker "Price Return": +$467.51.
        #expect(fifo.totalReturn(at: Self.price).rounded(2) == dec("467.52"))
        #expect(average.totalReturn(at: Self.price).rounded(2) == dec("467.52"))
    }

    @Test func dividendsAddToTotalReturn() {
        let trades = Self.trades + [.dividend(dec("2.24"), on: day("2026-10-01"))]
        let position = PositionCalculator.summarize(trades, method: .fifo)

        #expect(position.dividends == dec("2.24"))
        // Broker "Total Return": +$469.75.
        #expect(position.totalReturn(at: Self.price).rounded(2) == dec("469.76"))
        // Dividends don't change shares, cost or net invested.
        #expect(position.shares == dec("20.89397"))
        #expect(position.netInvested.rounded(2) == dec("2245.77"))
    }

    @Test func realizedByYear() {
        let position = PositionCalculator.summarize(Self.trades, method: .fifo)

        #expect(position.realizedPnL(inYear: 2026, calendar: utc).rounded(2) == dec("767.14"))
        #expect(position.realizedPnL(inYear: 2025, calendar: utc) == 0)
    }

    @Test func entryOrderDoesNotMatterAcrossDates() {
        // Newest trades entered first. Same-day trades keep their order,
        // because for FIFO the order within a day decides which lot is sold.
        let shuffled = Array(Self.trades.suffix(4) + Self.trades.prefix(11))
        let position = PositionCalculator.summarize(shuffled, method: .fifo)

        #expect(position.realizedPnL.rounded(2) == dec("767.14"))
    }
}

/// Smaller cases: fees, overselling, closed positions, ordering.
struct PositionRulesTests {
    @Test func feesCountAsCost() {
        let trades: [Trade] = [
            .buy(10, at: 10, on: day("2026-01-01"), fee: 1),
            .sell(10, at: 12, on: day("2026-02-01"), fee: 1),
        ]
        let position = PositionCalculator.summarize(trades, method: .fifo)

        // Paid 101, received 119.
        #expect(position.realizedPnL == 18)
        #expect(position.totalFees == 2)
        #expect(position.netInvested == -18)
    }

    @Test func fifoSellsOldestSharesFirst() {
        let trades: [Trade] = [
            .buy(1, at: 100, on: day("2026-01-01")),
            .buy(1, at: 200, on: day("2026-02-01")),
            .sell(1, at: 250, on: day("2026-03-01")),
        ]

        let fifo = PositionCalculator.summarize(trades, method: .fifo)
        #expect(fifo.realizedPnL == 150)      // sold the $100 share
        #expect(fifo.averageCost == 200)

        let average = PositionCalculator.summarize(trades, method: .average)
        #expect(average.realizedPnL == 100)   // sold a $150 average share
        #expect(average.averageCost == 150)
    }

    @Test func sellingMoreThanOwnedIsReported() {
        let trades: [Trade] = [
            .buy(2, at: 10, on: day("2026-01-01")),
            .sell(5, at: 10, on: day("2026-02-01")),
        ]
        let position = PositionCalculator.summarize(trades, method: .fifo)

        #expect(position.problems.count == 1)
        #expect(position.shares == 0) // only the 2 owned shares are sold
    }

    @Test func sameDayTradesKeepEntryOrder() {
        let trades: [Trade] = [
            .buy(5, at: 10, on: day("2026-01-01")),
            .sell(5, at: 12, on: day("2026-01-01")),
        ]
        let position = PositionCalculator.summarize(trades, method: .fifo)

        #expect(position.problems.isEmpty)
        #expect(position.realizedPnL == 10)
    }

    @Test func closedPositionKeepsItsProfit() {
        var portfolio = Portfolio(stocks: [
            StockHolding(name: "Sold", ticker: "OLD", trades: [
                .buy(10, at: 10, on: day("2026-01-01")),
                .sell(10, at: 15, on: day("2026-02-01")),
            ], currentPrice: 20),
            StockHolding(name: "Held", ticker: "NEW", shares: 1, averageCost: 100, currentPrice: 110),
        ])

        #expect(portfolio.closedStocks.map(\.ticker) == ["OLD"])
        #expect(portfolio.openStocks.map(\.ticker) == ["NEW"])
        #expect(portfolio.total(of: .stock) == 110)       // the closed one is worth nothing now
        #expect(portfolio.stockRealizedPnL == 50)
        #expect(portfolio.stockUnrealizedPnL == 10)
        #expect(portfolio.stockTotalReturn == 60)
        #expect(portfolio.largestStocks(limit: 5).map(\.ticker) == ["NEW"])

        portfolio.costBasisMethod = .average
        #expect(portfolio.stockTotalReturn == 60)
    }

    @Test func tradeChecks() {
        #expect(Trade.buy(0, at: 10, on: .now).validationProblems == ["Enter the number of shares"])
        #expect(Trade.dividend(0, on: .now).validationProblems == ["Enter the dividend amount"])
        #expect(Trade.buy(1, at: 10, on: .now, fee: -1).validationProblems == ["Fee can't be negative"])
        #expect(Trade.sell(1, at: 10, on: .now).validationProblems.isEmpty)
    }

    @Test func stockNeedsTradesAndNoOverselling() {
        var stock = StockHolding(name: "X", ticker: "X", currentPrice: 1)
        #expect(stock.validationProblems == ["Add at least one trade"])

        stock.trades = [.sell(1, at: 1, on: day("2026-01-01"))]
        #expect(stock.validationProblems.count == 1)
        #expect(stock.validationProblems[0].contains("only had"))
    }

    @Test func eachSaleKnowsItsGain() {
        let sale = Trade.sell(1, at: 250, on: day("2026-03-01"))
        let trades: [Trade] = [.buy(2, at: 100, on: day("2026-01-01")), sale]
        let position = PositionCalculator.summarize(trades, method: .fifo)

        #expect(position.realizedGain(forTrade: sale.id)?.gain == 150)
        #expect(position.realizedGain(forTrade: trades[0].id) == nil)
    }

    @Test func newestFirstOrderForTheTradeList() {
        let trades: [Trade] = [
            .buy(1, at: 1, on: day("2026-03-01"), note: "c"),
            .buy(1, at: 1, on: day("2026-01-01"), note: "a"),
            .buy(1, at: 1, on: day("2026-02-01"), note: "b"),
        ]

        #expect(PositionCalculator.inDateOrder(trades).map(\.note) == ["a", "b", "c"])
    }

    @Test func addAndRemoveTradesThroughPortfolio() {
        let stock = StockHolding(name: "X", ticker: "X", shares: 1, averageCost: 10, currentPrice: 10)
        var portfolio = Portfolio(stocks: [stock])
        let sale = Trade.sell(1, at: 15, on: .now)

        portfolio.upsertTrade(sale, inStock: stock.id)
        #expect(portfolio.stockRealizedPnL == 5)

        portfolio.removeTrade(id: sale.id)
        #expect(portfolio.stockRealizedPnL == 0)
        #expect(portfolio.stocks[0].trades.count == 1)
    }
}
