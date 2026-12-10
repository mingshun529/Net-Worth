import Foundation

/// US Treasury market yields for one day, by time to maturity
/// (1 month, 3 months, 1 year, 10 years, ...).
public struct YieldCurve: Equatable, Sendable {
    public struct Point: Equatable, Sendable {
        public let years: Double
        /// In percent (4.6 = 4.6%).
        public let rate: Double

        public init(years: Double, rate: Double) {
            self.years = years
            self.rate = rate
        }
    }

    /// The day these yields are for.
    public let date: Date
    /// Sorted by `years`.
    public let points: [Point]

    public init(date: Date, points: [Point]) {
        self.date = date
        self.points = points.sorted { $0.years < $1.years }
    }

    /// The yield in percent for `years` to maturity, read off the straight
    /// line between the two nearest points. Shorter or longer than the
    /// curve uses its end points.
    public func rate(forYears years: Double) -> Double? {
        guard let first = points.first, let last = points.last else { return nil }
        if years <= first.years { return first.rate }
        if years >= last.years { return last.rate }
        guard let upperIndex = points.firstIndex(where: { $0.years >= years }) else { return last.rate }
        let lower = points[upperIndex - 1], upper = points[upperIndex]
        let share = (years - lower.years) / (upper.years - lower.years)
        return lower.rate + share * (upper.rate - lower.rate)
    }
}

/// Where Treasury yields come from. Swappable, like `MarketDataProvider`.
public protocol YieldCurveProvider: Sendable {
    /// The most recent curve published on or before `date`.
    func latestCurve(asOf date: Date) async throws -> YieldCurve
}

/// Reads the US Treasury's daily yield curve CSV from home.treasury.gov.
/// Free, no key, updated each business day after the market closes.
public struct TreasuryYieldCurveProvider: YieldCurveProvider {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func latestCurve(asOf date: Date) async throws -> YieldCurve {
        let year = Calendar(identifier: .gregorian).component(.year, from: date)
        // Early in January this year's file can still be empty.
        for candidate in [year, year - 1] {
            let data: Data, response: URLResponse
            do {
                (data, response) = try await session.data(from: Self.url(year: candidate))
            } catch {
                throw MarketDataError.noConnection
            }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw MarketDataError.badResponse }
            if let curve = try? Self.parseCSV(String(decoding: data, as: UTF8.self), onOrBefore: date) {
                return curve
            }
        }
        throw MarketDataError.badResponse
    }

    static func url(year: Int) -> URL {
        URL(string: "https://home.treasury.gov/resource-center/data-chart-center/interest-rates/"
            + "daily-treasury-rates.csv/\(year)/all?type=daily_treasury_yield_curve"
            + "&field_tdr_date_value=\(year)&page&_format=csv")!
    }

    /// Reads the newest row on or before `date`. Columns look like
    /// `Date,"1 Mo","1.5 Month","2 Mo",...,"1 Yr",...,"30 Yr"`.
    public static func parseCSV(_ text: String, onOrBefore date: Date = .distantFuture) throws -> YieldCurve {
        let lines = text.split(whereSeparator: \.isNewline).map { line in
            line.split(separator: ",", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\" ")) }
        }
        guard let header = lines.first else { throw MarketDataError.badResponse }
        let terms = header.map(Self.years(fromLabel:))

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "America/New_York")
        formatter.dateFormat = "MM/dd/yyyy"

        let curves: [YieldCurve] = lines.dropFirst().compactMap { row in
            guard let day = row.first.flatMap(formatter.date(from:)), day <= date else { return nil }
            let points = zip(terms, row).compactMap { years, cell -> YieldCurve.Point? in
                guard let years, let rate = Double(cell) else { return nil }
                return YieldCurve.Point(years: years, rate: rate)
            }
            return points.isEmpty ? nil : YieldCurve(date: day, points: points)
        }
        guard let newest = curves.max(by: { $0.date < $1.date }) else { throw MarketDataError.badResponse }
        return newest
    }

    /// "3 Mo" → 0.25, "1.5 Month" → 0.125, "10 Yr" → 10. Nil for "Date".
    static func years(fromLabel label: String) -> Double? {
        let parts = label.split(separator: " ")
        guard parts.count == 2, let number = Double(parts[0]) else { return nil }
        if parts[1].hasPrefix("Mo") { return number / 12 }
        if parts[1].hasPrefix("Yr") || parts[1].hasPrefix("Year") { return number }
        return nil
    }
}
