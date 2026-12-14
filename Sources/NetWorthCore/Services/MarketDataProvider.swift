import Foundation

/// A stock, ETF or crypto found by searching, e.g. "Apple Inc. · AAPL · NASDAQ".
public struct SecuritySearchResult: Identifiable, Equatable, Sendable {
    public let symbol: String
    public let name: String
    public let exchange: String
    public let assetType: StockHolding.AssetType

    public var id: String { symbol }

    public init(symbol: String, name: String, exchange: String, assetType: StockHolding.AssetType) {
        self.symbol = symbol
        self.name = name
        self.exchange = exchange
        self.assetType = assetType
    }
}

/// The latest price for one symbol.
public struct Quote: Equatable, Sendable {
    public let symbol: String
    public let price: Decimal
    /// Yesterday's closing price, used for "Today" P&L.
    public let previousClose: Decimal?
    /// Currency of the price, e.g. "USD". Nil if the source didn't say.
    public let currency: String?
    /// When the price was set by the market.
    public let marketTime: Date?

    public init(symbol: String, price: Decimal, previousClose: Decimal?, currency: String?, marketTime: Date?) {
        self.symbol = symbol
        self.price = price
        self.previousClose = previousClose
        self.currency = currency
        self.marketTime = marketTime
    }

    /// True when the price isn't in US dollars (this app shows USD).
    public var isNonUSD: Bool {
        guard let currency else { return false }
        return currency.uppercased() != "USD"
    }
}

/// One day's closing price.
public struct DailyClose: Equatable, Sendable {
    public let date: Date
    public let close: Decimal

    public init(date: Date, close: Decimal) {
        self.date = date
        self.close = close
    }
}

/// A dividend: the ex-dividend date (you must own shares before this day)
/// and the amount per share.
public struct DividendEvent: Equatable, Sendable {
    public let exDate: Date
    public let amountPerShare: Decimal

    public init(exDate: Date, amountPerShare: Decimal) {
        self.exDate = exDate
        self.amountPerShare = amountPerShare
    }
}

/// Past closing prices and dividends for one ticker, oldest first.
/// Both are in each day's share terms (not adjusted for later splits).
public struct PriceHistory: Equatable, Sendable {
    public var closes: [DailyClose]
    public var dividends: [DividendEvent]

    public init(closes: [DailyClose] = [], dividends: [DividendEvent] = []) {
        self.closes = closes
        self.dividends = dividends
    }
}

public enum MarketDataError: LocalizedError, Equatable {
    case symbolNotFound(String)
    case noConnection
    case badResponse

    public var errorDescription: String? {
        switch self {
        case .symbolNotFound(let symbol): "Couldn't find \(symbol). Check the ticker."
        case .noConnection: "Couldn't connect. Check your internet connection."
        case .badResponse: "The price service sent something unexpected. Try again later."
        }
    }
}

/// Somewhere to look up stocks and their prices.
///
/// Screens only use this protocol, so the source can be swapped
/// (Yahoo today, Finnhub later) without changing any screen.
public protocol MarketDataProvider: Sendable {
    /// Finds stocks, ETFs and crypto matching a name or ticker.
    func search(_ query: String) async throws -> [SecuritySearchResult]

    /// The latest price for a ticker.
    func quote(for symbol: String) async throws -> Quote

    /// Daily closing prices and dividends between two dates, oldest first.
    /// Both are in each day's share terms (not adjusted for later stock
    /// splits), so they can be multiplied by the shares held on that day.
    func priceHistory(for symbol: String, from start: Date, to end: Date) async throws -> PriceHistory
}

extension Decimal {
    /// Rounds a price to a sensible precision: cents for normal prices,
    /// more decimals for tiny prices (e.g. some crypto at $0.000012).
    /// Price feeds often send values like 255.47000122070312.
    public var roundedPrice: Decimal {
        var value = self
        var result = Decimal()
        let scale = abs(value) >= 1 ? 2 : 8
        NSDecimalRound(&result, &value, scale, .plain)
        return result
    }

    /// Rounds an exchange rate to 4 decimals, e.g. 3.32514 → 3.3251.
    public var roundedRate: Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, 4, .plain)
        return result
    }
}
