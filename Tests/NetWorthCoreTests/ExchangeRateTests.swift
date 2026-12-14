import Foundation
import Testing
@testable import NetWorthCore

/// A pretend price service that only knows SGD → MYR.
private final class FakeRates: MarketDataProvider, @unchecked Sendable {
    var latest: Decimal?
    var closes: [DailyClose]
    private(set) var requested: [String] = []
    private(set) var historyRequests = 0
    private let lock = NSLock()

    init(latest: Decimal?, closes: [DailyClose] = []) {
        self.latest = latest
        self.closes = closes
    }

    func search(_ query: String) async throws -> [SecuritySearchResult] { [] }

    func quote(for symbol: String) async throws -> Quote {
        lock.withLock { requested.append(symbol) }
        guard let latest else { throw MarketDataError.noConnection }
        return Quote(symbol: symbol, price: latest, previousClose: nil, currency: "MYR", marketTime: nil)
    }

    func priceHistory(for symbol: String, from start: Date, to end: Date) async throws -> PriceHistory {
        lock.withLock { requested.append(symbol); historyRequests += 1 }
        return PriceHistory(closes: closes.reversed()) // out of order on purpose
    }
}

/// Checks that SGD expenses get the right day's rate.
struct ExchangeRateTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Singapore")!
        return calendar
    }

    /// Noon in Singapore on a December 2026 day.
    private func dec(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    /// Yahoo's forex days start at midnight London (8am Singapore).
    private func close(_ day: Int, _ rate: String) -> DailyClose {
        DailyClose(date: dec(day, hour: 8), close: Decimal(string: rate)!)
    }

    private var closes: [DailyClose] {
        // Fri 11, (weekend), Mon 14.
        [close(10, "3.3300"), close(11, "3.3310"), close(14, "3.3250")]
    }

    private func spending(_ expenses: Expense...) -> Spending {
        var spending = Spending()
        for expense in expenses { spending.save(expense, calendar: calendar) }
        return spending
    }

    @Test func pastDayGetsThatDaysCloseAsFinal() {
        var spending = spending(Expense(date: dec(10), amount: 100, currency: .sgd))
        let changed = spending.applyRates(closes: closes, today: dec(15), calendar: calendar)

        let expense = spending.expenses[0]
        #expect(changed)
        #expect(expense.rateToMYR == Decimal(string: "3.33"))
        #expect(!expense.rateIsEstimate)
        #expect(!expense.needsRate)
        #expect(expense.amountInMYR == 333)
    }

    @Test func weekendUsesFridaysClose() {
        var spending = spending(Expense(date: dec(13, hour: 22), amount: 10, currency: .sgd))
        spending.applyRates(closes: closes, today: dec(15), calendar: calendar)

        #expect(spending.expenses[0].rateToMYR == Decimal(string: "3.331"))
        #expect(!spending.expenses[0].rateIsEstimate)
    }

    @Test func todayGetsLatestRateAsEstimateThenTheDaysClose() {
        var spending = spending(Expense(date: dec(14, hour: 9), amount: 10, currency: .sgd))
        spending.setLatestRate(ExchangeRate(rate: Decimal(string: "3.3271")!, date: dec(14)))
        spending.applyRates(closes: closes, today: dec(14, hour: 20), calendar: calendar)

        #expect(spending.expenses[0].rateToMYR == Decimal(string: "3.3271"))
        #expect(spending.expenses[0].rateIsEstimate)
        #expect(spending.needsRates)

        // Next day: Monday's close is now final.
        spending.applyRates(closes: closes, today: dec(15), calendar: calendar)
        #expect(spending.expenses[0].rateToMYR == Decimal(string: "3.325"))
        #expect(!spending.expenses[0].rateIsEstimate)
        #expect(!spending.needsRates)
    }

    @Test func offlineWithNoRateStaysEmptyAndMYRIsUntouched() {
        var spending = spending(
            Expense(date: dec(10), amount: 10, currency: .sgd),
            Expense(date: dec(10), amount: 20, currency: .myr)
        )
        let changed = spending.applyRates(closes: [], today: dec(15), calendar: calendar)

        #expect(!changed)
        #expect(spending.expenses.first { $0.currency == .sgd }?.rateToMYR == nil)
        #expect(spending.expenses.first { $0.currency == .myr }?.rateToMYR == 1)
        #expect(spending.oldestDateNeedingRate == dec(10))
    }

    @Test func finalRateIsNotChangedLater() {
        var spending = spending(Expense(date: dec(10), amount: 10, currency: .sgd))
        spending.applyRates(closes: closes, today: dec(15), calendar: calendar)
        let changed = spending.applyRates(closes: [close(10, "9.9")], today: dec(16), calendar: calendar)

        #expect(!changed)
        #expect(spending.expenses[0].rateToMYR == Decimal(string: "3.33"))
    }

    @Test func movingAnExpenseToAnotherDayLooksTheRateUpAgain() {
        var spending = spending(Expense(date: dec(10), amount: 10, currency: .sgd))
        spending.applyRates(closes: closes, today: dec(15), calendar: calendar)

        var moved = spending.expenses[0]
        moved.date = dec(14)
        spending.save(moved, calendar: calendar)
        #expect(spending.expenses[0].rateToMYR == nil)

        var renamed = spending.expenses[0]
        renamed.note = "Lunch"
        renamed.rateToMYR = 3
        spending.save(renamed, calendar: calendar)
        #expect(spending.expenses[0].rateToMYR == 3) // same day: rate kept
    }

    @Test func expensesSavedBeforeStep14StillLoad() throws {
        let json = """
        {"id": "33333333-3333-3333-3333-333333333333", "date": "2026-12-10T04:00:00Z", "amount": 5,
         "currency": "sgd", "categoryID": "00000000-0000-0000-0000-0000000000FF", "note": "", "rateToMYR": 3.3}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let expense = try decoder.decode(Expense.self, from: Data(json.utf8))

        #expect(expense.rateToMYR == Decimal(string: "3.3"))
        #expect(!expense.rateIsEstimate)
    }

    @Test func loaderAsksOnlyForTheCurrencyPair() async {
        let market = FakeRates(latest: Decimal(string: "3.3271"), closes: closes)
        let loader = ExchangeRateLoader(provider: market)

        let withHistory = await loader.load(historyFrom: dec(10), today: dec(15))
        #expect(withHistory.latest?.rate == Decimal(string: "3.3271"))
        #expect(withHistory.closes.map(\.date) == closes.map(\.date)) // sorted oldest first
        #expect(withHistory.failure == nil)

        let latestOnly = await loader.load(historyFrom: nil, today: dec(15))
        #expect(latestOnly.closes.isEmpty)
        #expect(market.historyRequests == 1)
        #expect(Set(market.requested) == ["SGDMYR=X"])
    }

    @Test func loaderReportsAFailure() async {
        let result = await ExchangeRateLoader(provider: FakeRates(latest: nil)).load(historyFrom: nil, today: dec(15))

        #expect(result.latest == nil)
        #expect(result.failure != nil)
    }

    @Test func yahooKeepsFourDecimalsForExchangeRates() throws {
        let json = #"{"chart": {"result": [{"meta": {"symbol": "SGDMYR=X", "currency": "MYR", "regularMarketPrice": 3.32714992}}]}}"#
        let rate = try YahooMarketDataProvider.parseQuote(Data(json.utf8), symbol: "SGDMYR=X")
        let stock = try YahooMarketDataProvider.parseQuote(Data(json.utf8), symbol: "AAPL")

        #expect(rate.price == Decimal(string: "3.3271"))
        #expect(stock.price == Decimal(string: "3.33"))
    }
}
