import Foundation
import Testing
@testable import NetWorthCore

/// Checks reading Yahoo's responses, using saved examples (no internet needed).
struct YahooParsingTests {
    @Test func searchKeepsOnlyHoldableTypes() throws {
        let json = """
        {"quotes": [
          {"symbol": "AAPL", "shortname": "Apple Inc.", "longname": "Apple Inc.", "exchDisp": "NASDAQ", "quoteType": "EQUITY"},
          {"symbol": "SAAPL=F", "shortname": "Apple Futures", "exchDisp": "CME", "quoteType": "FUTURE"},
          {"symbol": "VOO", "shortname": "Vanguard S&P 500 ETF", "exchDisp": "NYSE Arca", "quoteType": "ETF"},
          {"symbol": "BTC-USD", "shortname": "Bitcoin USD", "exchDisp": "CCC", "quoteType": "CRYPTOCURRENCY"},
          {"symbol": "^GSPC", "shortname": "S&P 500", "exchDisp": "SNP", "quoteType": "INDEX"}
        ]}
        """
        let results = try YahooMarketDataProvider.parseSearchResults(Data(json.utf8))

        #expect(results.map(\.symbol) == ["AAPL", "VOO", "BTC-USD"])
        #expect(results.map(\.assetType) == [.stock, .etf, .crypto])
        #expect(results[1].name == "Vanguard S&P 500 ETF") // falls back to shortname
        #expect(results[0].exchange == "NASDAQ")
    }

    @Test func searchWithNoQuotesIsEmpty() throws {
        let results = try YahooMarketDataProvider.parseSearchResults(Data(#"{"count": 0}"#.utf8))

        #expect(results.isEmpty)
    }

    @Test func searchWithGarbageThrows() {
        #expect(throws: MarketDataError.badResponse) {
            try YahooMarketDataProvider.parseSearchResults(Data("<html>".utf8))
        }
    }

    @Test func quoteReadsAndRoundsPrice() throws {
        let json = """
        {"chart": {"result": [{"meta": {
          "symbol": "AAPL", "currency": "USD",
          "regularMarketPrice": 354.0500030517578,
          "chartPreviousClose": 349.46,
          "regularMarketTime": 1796763601
        }}], "error": null}}
        """
        let quote = try YahooMarketDataProvider.parseQuote(Data(json.utf8), symbol: "AAPL")

        #expect(quote.symbol == "AAPL")
        #expect(quote.price == Decimal(string: "354.05"))
        #expect(quote.previousClose == Decimal(string: "349.46"))
        #expect(quote.currency == "USD")
        #expect(quote.isNonUSD == false)
        #expect(quote.marketTime == Date(timeIntervalSince1970: 1_796_763_601))
    }

    @Test func quoteForUnknownSymbolThrowsNotFound() {
        let json = #"{"chart": {"result": null, "error": {"code": "Not Found"}}}"#

        #expect(throws: MarketDataError.symbolNotFound("NOPE")) {
            try YahooMarketDataProvider.parseQuote(Data(json.utf8), symbol: "NOPE")
        }
    }

    @Test func nonUSDPriceIsFlagged() {
        let quote = Quote(symbol: "D05.SI", price: 40, previousClose: nil, currency: "SGD", marketTime: nil)

        #expect(quote.isNonUSD)
    }
}

struct PriceRoundingTests {
    @Test func normalPricesRoundToCents() {
        #expect(Decimal(string: "255.47000122070312")!.roundedPrice == Decimal(string: "255.47"))
        #expect(Decimal(string: "99.995")!.roundedPrice == 100)
    }

    @Test func tinyPricesKeepMoreDecimals() {
        #expect(Decimal(string: "0.0000123456789")!.roundedPrice == Decimal(string: "0.00001235"))
    }
}

struct LenientNumberTests {
    private let parser = LenientNumberFormat().parseStrategy

    @Test func acceptsHowPeopleTypeMoney() throws {
        #expect(try parser.parse("$1,250.50") == Decimal(string: "1250.5"))
        #expect(try parser.parse("1 250.5") == Decimal(string: "1250.5"))
        #expect(try parser.parse("1250") == 1250)
        #expect(try parser.parse(".5") == Decimal(string: "0.5"))
        #expect(try parser.parse("-42.10") == Decimal(string: "-42.1"))
    }

    @Test func rejectsThingsThatArentNumbers() {
        #expect(throws: LenientNumberFormat.Strategy.InvalidNumber.self) { try parser.parse("") }
        #expect(throws: LenientNumberFormat.Strategy.InvalidNumber.self) { try parser.parse("abc") }
        #expect(throws: LenientNumberFormat.Strategy.InvalidNumber.self) { try parser.parse("1.2.3") }
    }

    @Test func showsNumbersPlainForEditing() {
        #expect(LenientNumberFormat().format(Decimal(string: "1250.5")!) == "1250.5")
        #expect(LenientNumberFormat().format(Decimal(string: "0.00001235")!) == "0.00001235")
    }
}

struct StockValidationTests {
    @Test func needsNameAndShares() {
        let blank = StockHolding()

        #expect(blank.validationProblems == ["Enter a name", "Enter how many shares you own"])
    }

    @Test func rejectsNegativePrices() {
        let stock = StockHolding(name: "X", ticker: "X", shares: 1, averageCost: -5, currentPrice: 10)

        #expect(stock.validationProblems == ["Prices can't be negative"])
    }

    @Test func completeStockIsValid() {
        let stock = StockHolding(name: "Apple", ticker: "AAPL", shares: 3, averageCost: 100, currentPrice: 120)

        #expect(stock.isValid)
    }

    @Test func otherItemsOnlyNeedAName() {
        #expect(CashAccount().validationProblems == ["Enter a name"])
        #expect(CashAccount(name: "Savings", balance: 0).isValid)
    }
}
