import Foundation

/// Stock positions and P&L across all stocks, using the portfolio's
/// cost-basis method.
extension Portfolio {
    // MARK: Positions

    /// One stock's position, using this portfolio's cost-basis method.
    public func position(of stock: StockHolding) -> PositionSummary {
        stock.position(costBasisMethod)
    }

    public func stock(id: UUID) -> StockHolding? {
        stocks.first { $0.id == id }
    }

    /// Stocks you still hold shares of.
    public var openStocks: [StockHolding] { stocks.filter { !$0.isClosed } }

    /// Stocks you've sold completely. Their realized P&L still counts.
    public var closedStocks: [StockHolding] { stocks.filter(\.isClosed) }

    // MARK: Totals across stocks

    /// What the shares you hold cost.
    public var stockCostBasis: Decimal {
        stocks.sum { position(of: $0).costBasis }
    }

    /// Gain or loss on shares you still hold.
    public var stockUnrealizedPnL: Decimal {
        stocks.sum { position(of: $0).unrealizedPnL(at: $0.currentPrice) }
    }

    /// Unrealized P&L as a fraction of cost (0.25 = +25%). Nil when cost is 0.
    public var stockUnrealizedPnLPercent: Decimal? {
        stockCostBasis > 0 ? stockUnrealizedPnL / stockCostBasis : nil
    }

    /// Profit from everything sold so far, including closed positions.
    public var stockRealizedPnL: Decimal {
        stocks.sum { position(of: $0).realizedPnL }
    }

    /// Profit from sales in one calendar year (e.g. for taxes).
    public func stockRealizedPnL(inYear year: Int, calendar: Calendar = .current) -> Decimal {
        stocks.sum { position(of: $0).realizedPnL(inYear: year, calendar: calendar) }
    }

    public var stockDividends: Decimal {
        stocks.sum { position(of: $0).dividends }
    }

    /// Realized + unrealized + dividends across all stocks.
    public var stockTotalReturn: Decimal {
        stockRealizedPnL + stockUnrealizedPnL + stockDividends
    }

    /// Money put into stocks minus money taken out by selling.
    public var stockNetInvested: Decimal {
        stocks.sum { position(of: $0).netInvested }
    }

    /// Total return as a fraction of net invested. Nil when nothing is invested.
    public var stockTotalReturnPercent: Decimal? {
        stockNetInvested > 0 ? stockTotalReturn / stockNetInvested : nil
    }

    // MARK: Changing trades

    /// Adds or updates a trade in one stock. Does nothing if the stock isn't found.
    public mutating func upsertTrade(_ trade: Trade, inStock stockID: UUID) {
        guard let index = stocks.firstIndex(where: { $0.id == stockID }) else { return }
        stocks[index].upsert(trade)
    }

    /// Removes a trade from whichever stock has it.
    public mutating func removeTrade(id: UUID) {
        for index in stocks.indices {
            stocks[index].removeTrade(id: id)
        }
    }
}
