import Foundation

/// Standard bond maths for bonds paying a coupon twice a year
/// (like US Treasuries). Prices are per 100 of face value; yields are
/// yearly rates as fractions (0.046 = 4.6%), compounded twice a year.
public enum BondMath {
    /// Coupon dates every 6 months back from maturity, oldest first.
    /// Goes back far enough to cover any purchase (50 years).
    public static func couponDates(maturity: Date, calendar: Calendar = .current) -> [Date] {
        (0...100).reversed().compactMap { step in
            calendar.date(byAdding: .month, value: -6 * step, to: maturity)
        }
    }

    /// The coupon period that `date` falls in, and how many coupons are left
    /// (counting the next one). Nil if the bond has matured.
    static func period(on date: Date, maturity: Date, calendar: Calendar)
        -> (previous: Date, next: Date, remaining: Int)?
    {
        guard date < maturity else { return nil }
        let dates = couponDates(maturity: maturity, calendar: calendar)
        guard let nextIndex = dates.firstIndex(where: { $0 > date }), nextIndex > 0 else { return nil }
        return (dates[nextIndex - 1], dates[nextIndex], dates.count - nextIndex)
    }

    /// Interest earned since the last coupon, per 100 of face value.
    /// A buyer pays this to the seller on top of the price.
    public static func accruedInterest(couponRate: Double, settlement: Date, maturity: Date,
                                       calendar: Calendar = .current) -> Double {
        guard let period = period(on: settlement, maturity: maturity, calendar: calendar) else { return 0 }
        return couponRate / 2 * fraction(from: period.previous, to: settlement, of: period)
    }

    /// The clean price (without accrued interest) for a given yield.
    public static func cleanPrice(yield: Double, couponRate: Double, settlement: Date, maturity: Date,
                                  calendar: Calendar = .current) -> Double {
        guard let period = period(on: settlement, maturity: maturity, calendar: calendar) else { return 100 }
        let coupon = couponRate / 2
        let perPeriod = 1 + yield / 2
        // Periods until the next coupon (a fraction), then whole periods.
        let first = fraction(from: settlement, to: period.next, of: period)
        var dirty = 0.0
        for k in 0..<period.remaining {
            dirty += coupon / pow(perPeriod, Double(k) + first)
        }
        dirty += 100 / pow(perPeriod, Double(period.remaining - 1) + first)
        let accrued = coupon * fraction(from: period.previous, to: settlement, of: period)
        return dirty - accrued
    }

    /// The yield to maturity for a clean price, found by halving the search
    /// range until it fits. Nil if no yield between −50% and 100% fits.
    public static func yield(cleanPrice: Double, couponRate: Double, settlement: Date, maturity: Date,
                             calendar: Calendar = .current) -> Double? {
        guard period(on: settlement, maturity: maturity, calendar: calendar) != nil else { return nil }
        func price(_ y: Double) -> Double {
            Self.cleanPrice(yield: y, couponRate: couponRate, settlement: settlement,
                            maturity: maturity, calendar: calendar)
        }
        var low = -0.5, high = 1.0
        // Higher yield → lower price.
        guard price(low) >= cleanPrice, price(high) <= cleanPrice else { return nil }
        for _ in 0..<100 {
            let mid = (low + high) / 2
            if price(mid) > cleanPrice { low = mid } else { high = mid }
        }
        return (low + high) / 2
    }

    /// Years from `date` to `maturity` (actual days / 365.25).
    public static func yearsToMaturity(from date: Date, to maturity: Date) -> Double {
        maturity.timeIntervalSince(date) / (365.25 * 86_400)
    }

    private static func fraction(from start: Date, to end: Date,
                                 of period: (previous: Date, next: Date, remaining: Int)) -> Double {
        end.timeIntervalSince(start) / period.next.timeIntervalSince(period.previous)
    }
}
