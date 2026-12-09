import Foundation

/// Values Treasuries from the yield curve: finds the market yield for the
/// bond's time left, turns it into a price, and adds accrued interest.
/// Checked against a broker: 98.443 vs 98.4375 for a 2.25% Aug 2027 note.
public enum BondPricer {
    /// The bond with today's price, yield and value. Bonds that aren't
    /// priced from Treasury rates, or are missing details, are returned as is.
    public static func priced(_ bond: BondHolding, with curve: YieldCurve, on date: Date,
                              calendar: Calendar = .current) -> BondHolding {
        guard bond.usesTreasuryPricing, let face = bond.faceValue, face > 0,
              let maturity = bond.maturityDate else { return bond }

        var result = bond
        result.priceUpdatedAt = date
        guard date < maturity else {
            // Matured: you get the face value back.
            result.marketPrice = 100
            result.marketYield = nil
            result.amount = face
            return result
        }
        guard let ratePercent = curve.rate(forYears: BondMath.yearsToMaturity(from: date, to: maturity)) else {
            return bond
        }
        let coupon = bond.couponRate.doubleValue
        let clean = BondMath.cleanPrice(yield: ratePercent / 100, couponRate: coupon,
                                        settlement: date, maturity: maturity, calendar: calendar)
        let accrued = BondMath.accruedInterest(couponRate: coupon, settlement: date,
                                               maturity: maturity, calendar: calendar)
        result.marketPrice = Decimal(clean).rounded(places: 4)
        result.marketYield = Decimal(ratePercent).rounded(places: 3)
        result.amount = (face * Decimal(clean + accrued) / 100).roundedToCents
        return result
    }
}

extension Portfolio {
    /// Bonds valued from Treasury rates.
    public var treasuryBonds: [BondHolding] { bonds.filter(\.usesTreasuryPricing) }

    /// Re-values every Treasury from the yield curve.
    public mutating func applyYieldCurve(_ curve: YieldCurve, on date: Date, calendar: Calendar = .current) {
        bonds = bonds.map { BondPricer.priced($0, with: curve, on: date, calendar: calendar) }
    }

    /// Bond coupons received so far (bonds with a purchase date).
    public func bondCouponsReceived(asOf date: Date, calendar: Calendar = .current) -> Decimal {
        bonds.compactMap { $0.couponsReceived(asOf: date, calendar: calendar) }.sum { $0 }
    }
}
