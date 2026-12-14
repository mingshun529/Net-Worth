import Foundation

/// How many ringgit one Singapore dollar was worth, and when that was known.
public struct ExchangeRate: Codable, Equatable, Sendable {
    public var rate: Decimal
    public var date: Date

    public init(rate: Decimal, date: Date) {
        self.rate = rate
        self.date = date
    }
}

extension Spending {
    /// The oldest day an SGD expense still needs a rate for, or nil if none do.
    public var oldestDateNeedingRate: Date? {
        expenses.filter(\.needsRate).map(\.date).min()
    }

    /// True if any SGD expense still needs its day's rate.
    public var needsRates: Bool { expenses.contains(where: \.needsRate) }

    /// Stores the latest downloaded rate.
    public mutating func setLatestRate(_ rate: ExchangeRate) {
        latestRate = rate
    }

    /// Gives every SGD expense that needs one a rate, and reports whether
    /// anything changed.
    ///
    /// - A day that's over gets that day's closing rate (or the last close
    ///   before it, for weekends and holidays). That rate is final.
    /// - Today, or a day with no close downloaded yet, gets `latestRate` as
    ///   an estimate, replaced later by the day's close.
    ///
    /// `closes` must be oldest first.
    @discardableResult
    public mutating func applyRates(
        closes: [DailyClose],
        today: Date,
        calendar: Calendar = .current
    ) -> Bool {
        let startOfToday = calendar.startOfDay(for: today)
        var changed = false

        for index in expenses.indices where expenses[index].needsRate {
            let expense = expenses[index]
            let day = calendar.startOfDay(for: expense.date)
            var rate: Decimal?
            var isEstimate = true

            if day < startOfToday,
               let close = closes.last(where: { calendar.startOfDay(for: $0.date) <= day }) {
                rate = close.close
                isEstimate = false
            } else if let latestRate {
                rate = latestRate.rate
            }

            if let rate, rate != expense.rateToMYR || isEstimate != expense.rateIsEstimate {
                expenses[index].rateToMYR = rate
                expenses[index].rateIsEstimate = isEstimate
                changed = true
            }
        }
        return changed
    }
}

/// Downloads SGD → MYR rates from the market data service. Only the
/// currency pair is sent, never your amounts.
public struct ExchangeRateLoader: Sendable {
    /// Yahoo's ticker for "1 SGD in MYR".
    public static let sgdToMYR = "SGDMYR=X"

    public struct Result: Sendable {
        /// The latest rate, or nil if it couldn't be downloaded.
        public var latest: ExchangeRate?
        /// Daily closing rates, oldest first (empty if not needed or failed).
        public var closes: [DailyClose]
        /// What went wrong, if anything did.
        public var failure: String?
    }

    private let provider: any MarketDataProvider

    public init(provider: any MarketDataProvider) {
        self.provider = provider
    }

    /// Gets the latest rate and, if `historyFrom` is given, daily closes from
    /// a week before that day (to cover weekends and holidays) until today.
    public func load(historyFrom start: Date?, today: Date) async -> Result {
        async let latestQuote = Swift.Result { try await provider.quote(for: Self.sgdToMYR) }
        async let history = loadHistory(from: start, today: today)
        let (quote, closes) = await (latestQuote, history)

        var result = Result(latest: nil, closes: [], failure: nil)
        switch quote {
        case .success(let quote):
            result.latest = ExchangeRate(rate: quote.price, date: quote.marketTime ?? today)
        case .failure(let error):
            result.failure = error.localizedDescription
        }
        switch closes {
        case .success(let history):
            result.closes = history.closes.sorted { $0.date < $1.date }
        case .failure(let error):
            result.failure = result.failure ?? error.localizedDescription
        case nil:
            break
        }
        return result
    }

    private func loadHistory(from start: Date?, today: Date) async -> Swift.Result<PriceHistory, Error>? {
        guard let start else { return nil }
        return await Swift.Result {
            try await provider.priceHistory(
                for: Self.sgdToMYR,
                from: start.addingTimeInterval(-7 * 86_400),
                to: today.addingTimeInterval(86_400)
            )
        }
    }
}

extension Swift.Result where Failure == Error {
    /// Like `Result(catching:)`, for async work.
    init(_ body: () async throws -> Success) async {
        do {
            self = .success(try await body())
        } catch {
            self = .failure(error)
        }
    }
}
