import Foundation

/// Looks up stocks and prices from Yahoo Finance's public web endpoints.
///
/// No API key needed. These endpoints aren't an official API, so they could
/// change; if that happens, add another `MarketDataProvider` and switch to it.
/// Only search text and ticker symbols are sent, never your amounts.
public final class YahooMarketDataProvider: MarketDataProvider {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: MarketDataProvider

    public func search(_ query: String) async throws -> [SecuritySearchResult] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return [] }

        var components = URLComponents(string: "https://query1.finance.yahoo.com/v1/finance/search")!
        components.queryItems = [
            URLQueryItem(name: "q", value: text),
            URLQueryItem(name: "quotesCount", value: "10"),
            URLQueryItem(name: "newsCount", value: "0"),
            URLQueryItem(name: "listsCount", value: "0"),
        ]
        let data = try await fetch(components.url!, symbol: text)
        return try Self.parseSearchResults(data)
    }

    public func quote(for symbol: String) async throws -> Quote {
        let ticker = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !ticker.isEmpty,
              let path = ticker.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://query1.finance.yahoo.com/v8/finance/chart/\(path)?range=1d&interval=1d")
        else { throw MarketDataError.symbolNotFound(symbol) }

        let data = try await fetch(url, symbol: ticker)
        return try Self.parseQuote(data, symbol: ticker)
    }

    public func priceHistory(for symbol: String, from start: Date, to end: Date) async throws -> PriceHistory {
        let ticker = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !ticker.isEmpty,
              let path = ticker.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://query1.finance.yahoo.com/v8/finance/chart/\(path)"
                  + "?period1=\(Int(start.timeIntervalSince1970))&period2=\(Int(end.timeIntervalSince1970))"
                  + "&interval=1d&events=div,split")
        else { throw MarketDataError.symbolNotFound(symbol) }

        let data = try await fetch(url, symbol: ticker)
        return try Self.parsePriceHistory(data, symbol: ticker)
    }

    // MARK: Network

    private func fetch(_ url: URL, symbol: String) async throws -> Data {
        var request = URLRequest(url: url)
        // Yahoo rejects requests without a browser-like User-Agent.
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw MarketDataError.noConnection
        }

        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return data
        case 404: throw MarketDataError.symbolNotFound(symbol)
        default: throw MarketDataError.badResponse
        }
    }

    // MARK: Parsing (static so tests can feed in saved responses)

    static func parseSearchResults(_ data: Data) throws -> [SecuritySearchResult] {
        struct Response: Decodable {
            struct Item: Decodable {
                let symbol: String?
                let shortname: String?
                let longname: String?
                let exchDisp: String?
                let quoteType: String?
            }
            let quotes: [Item]?
        }

        guard let response = try? JSONDecoder().decode(Response.self, from: data) else {
            throw MarketDataError.badResponse
        }
        return (response.quotes ?? []).compactMap { item in
            // Keep only things you can hold as shares: skip futures, options, indexes...
            guard let symbol = item.symbol,
                  let type = assetType(forYahooType: item.quoteType)
            else { return nil }
            return SecuritySearchResult(
                symbol: symbol,
                name: item.longname ?? item.shortname ?? symbol,
                exchange: item.exchDisp ?? "",
                assetType: type
            )
        }
    }

    /// Exchange rates (Yahoo tickers like "SGDMYR=X") keep 4 decimals;
    /// everything else is rounded like a price.
    static func rounding(for symbol: String) -> (Decimal) -> Decimal {
        symbol.uppercased().hasSuffix("=X") ? { $0.roundedRate } : { $0.roundedPrice }
    }

    static func parseQuote(_ data: Data, symbol: String) throws -> Quote {
        struct Response: Decodable {
            struct Chart: Decodable { let result: [Result]? }
            struct Result: Decodable { let meta: Meta }
            struct Meta: Decodable {
                let symbol: String?
                let currency: String?
                let regularMarketPrice: Decimal?
                let previousClose: Decimal?
                let chartPreviousClose: Decimal?
                let regularMarketTime: TimeInterval?
            }
            let chart: Chart
        }

        guard let response = try? JSONDecoder().decode(Response.self, from: data) else {
            throw MarketDataError.badResponse
        }
        guard let meta = response.chart.result?.first?.meta,
              let price = meta.regularMarketPrice
        else { throw MarketDataError.symbolNotFound(symbol) }

        let round = rounding(for: symbol)
        return Quote(
            symbol: meta.symbol ?? symbol,
            price: round(price),
            previousClose: (meta.previousClose ?? meta.chartPreviousClose).map(round),
            currency: meta.currency,
            marketTime: meta.regularMarketTime.map { Date(timeIntervalSince1970: $0) }
        )
    }

    static func parsePriceHistory(_ data: Data, symbol: String) throws -> PriceHistory {
        struct Response: Decodable {
            struct Chart: Decodable { let result: [Result]? }
            struct Result: Decodable {
                let timestamp: [TimeInterval]?
                let indicators: Indicators
                let events: Events?
            }
            struct Indicators: Decodable { let quote: [QuoteBlock] }
            struct QuoteBlock: Decodable { let close: [Decimal?]? }
            struct Events: Decodable {
                let splits: [String: Split]?
                let dividends: [String: Dividend]?
            }
            struct Split: Decodable {
                let date: TimeInterval
                let numerator: Decimal
                let denominator: Decimal
            }
            struct Dividend: Decodable {
                let date: TimeInterval
                let amount: Decimal
            }
            let chart: Chart
        }

        guard let response = try? JSONDecoder().decode(Response.self, from: data) else {
            throw MarketDataError.badResponse
        }
        guard let result = response.chart.result?.first else {
            throw MarketDataError.symbolNotFound(symbol)
        }

        let splits = result.events?.splits.map { Array($0.values) } ?? []
        // Yahoo adjusts old prices and dividends for later splits (e.g. halves
        // them after a 2-for-1). This undoes that, so amounts match the shares
        // actually held on that day.
        func splitFactor(after time: TimeInterval) -> Decimal {
            splits
                .filter { $0.date > time && $0.denominator != 0 }
                .reduce(Decimal(1)) { $0 * $1.numerator / $1.denominator }
        }

        let round = rounding(for: symbol)
        let times = result.timestamp ?? []
        let rawCloses = result.indicators.quote.first?.close ?? []
        var closes: [DailyClose] = []
        for (index, time) in times.enumerated() where index < rawCloses.count {
            guard let close = rawCloses[index] else { continue } // days with no trading
            closes.append(DailyClose(date: Date(timeIntervalSince1970: time),
                                     close: round(close * splitFactor(after: time))))
        }

        let dividends = (result.events?.dividends.map { Array($0.values) } ?? [])
            .sorted { $0.date < $1.date }
            .map { DividendEvent(exDate: Date(timeIntervalSince1970: $0.date),
                                 amountPerShare: $0.amount * splitFactor(after: $0.date)) }

        return PriceHistory(closes: closes, dividends: dividends)
    }

    /// Maps Yahoo's type names to ours. Nil for types we don't track.
    static func assetType(forYahooType type: String?) -> StockHolding.AssetType? {
        switch type?.uppercased() {
        case "EQUITY": .stock
        case "ETF", "MUTUALFUND": .etf
        case "CRYPTOCURRENCY": .crypto
        default: nil
        }
    }
}
