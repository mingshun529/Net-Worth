import Foundation

/// A bond, Treasury or similar fixed-income investment.
///
/// Bonds are described like a broker does: a face value (what you get back
/// at maturity), a coupon rate on that face value, and the price you paid
/// per 100 of face value. US Treasuries can be valued every day from the
/// Treasury's yield curve (see `BondPricer`); other bonds use the value you type.
public struct BondHolding: PortfolioItem {
    public static var kind: ItemKind { .bond }
    public static var storage: WritableKeyPath<Portfolio, [BondHolding]> { \.bonds }

    public var id: UUID
    public var name: String
    /// What the bond is worth now, including interest earned since the last
    /// coupon. Typed by you, or filled in from Treasury rates.
    public var amount: Decimal
    /// Yearly interest rate in percent of face value (2.25 means 2.25%).
    public var couponRate: Decimal
    public var maturityDate: Date?

    // Added in Step 11. Optional, so older files still load.

    /// What you get back at maturity (e.g. 1500). Nil for bonds entered
    /// before Step 11, where only the value is known.
    public var faceValue: Decimal?
    /// The price you paid per 100 of face value (98 9/32 → 98.28125).
    public var pricePaid: Decimal?
    public var purchaseDate: Date?
    /// True to value the bond from the US Treasury yield curve every day.
    public var pricedFromTreasuryRates: Bool?
    /// Today's price per 100 of face value, without accrued interest
    /// (the "clean" price brokers show). Set by `BondPricer`.
    public var marketPrice: Decimal?
    /// Today's market yield in percent, used to work out `marketPrice`.
    public var marketYield: Decimal?
    public var priceUpdatedAt: Date?

    public init(
        id: UUID = UUID(),
        name: String,
        amount: Decimal,
        couponRate: Decimal = 0,
        maturityDate: Date? = nil,
        faceValue: Decimal? = nil,
        pricePaid: Decimal? = nil,
        purchaseDate: Date? = nil,
        pricedFromTreasuryRates: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.couponRate = couponRate
        self.maturityDate = maturityDate
        self.faceValue = faceValue
        self.pricePaid = pricePaid
        self.purchaseDate = purchaseDate
        self.pricedFromTreasuryRates = pricedFromTreasuryRates
    }

    /// A new bond starts as a Treasury priced from market rates.
    public init() {
        self.init(name: "", amount: 0, pricedFromTreasuryRates: true)
    }

    public var value: Decimal { amount }

    public var usesTreasuryPricing: Bool { pricedFromTreasuryRates ?? false }

    /// Face value, or the value for older bonds that have none.
    public var principal: Decimal { faceValue ?? amount }

    /// Interest paid per year: coupon rate × face value.
    public var annualIncome: Decimal { principal * couponRate / 100 }

    /// One coupon payment (Treasuries pay twice a year).
    public var couponPayment: Decimal { (annualIncome / 2).roundedToCents }

    /// What you paid, without accrued interest. Nil if price paid is unknown.
    public var cost: Decimal? {
        guard let faceValue, let pricePaid else { return nil }
        return (faceValue * pricePaid / 100).roundedToCents
    }

    /// Change in price since you bought, in dollars (accrued interest left out).
    public var priceGain: Decimal? {
        guard let faceValue, let pricePaid, let marketPrice else { return nil }
        return (faceValue * (marketPrice - pricePaid) / 100).roundedToCents
    }

    /// What you'll make on price if you hold to maturity: face value − cost.
    public var gainAtMaturity: Decimal? {
        guard let faceValue, let cost else { return nil }
        return faceValue - cost
    }

    /// Used to sort bonds with no maturity date last.
    public var maturitySortDate: Date { maturityDate ?? .distantFuture }

    public var validationProblems: [String] {
        var problems: [String] = []
        if !hasName { problems.append("Enter a name") }
        if usesTreasuryPricing {
            if (faceValue ?? 0) <= 0 { problems.append("Enter the face value") }
            if maturityDate == nil { problems.append("Enter the maturity date") }
        }
        if let pricePaid, pricePaid <= 0 { problems.append("Price paid must be above 0") }
        if couponRate < 0 { problems.append("Coupon rate can't be negative") }
        return problems
    }

    /// Before the first market price, a Treasury is worth what you paid.
    public func normalized() -> BondHolding {
        var copy = self
        copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if copy.usesTreasuryPricing, copy.marketPrice == nil, let cost = copy.cost {
            copy.amount = cost
        }
        return copy
    }
}

// MARK: Coupons

extension BondHolding {
    /// Coupon payment dates, oldest first (every 6 months back from maturity).
    public func couponDates(calendar: Calendar = .current) -> [Date] {
        guard let maturityDate else { return [] }
        return BondMath.couponDates(maturity: maturityDate, calendar: calendar)
    }

    /// The next coupon date after `date`. Nil once the bond has matured.
    public func nextCouponDate(after date: Date, calendar: Calendar = .current) -> Date? {
        guard couponRate > 0 else { return nil }
        return couponDates(calendar: calendar).first { $0 > date }
    }

    /// Coupons paid to you between buying and `date`.
    /// Nil when the purchase date or face value is unknown.
    public func couponsReceived(asOf date: Date, calendar: Calendar = .current) -> Decimal? {
        guard faceValue != nil, let purchaseDate else { return nil }
        let count = couponDates(calendar: calendar).filter { $0 > purchaseDate && $0 <= date }.count
        return couponPayment * Decimal(count)
    }

    /// The yield to maturity you locked in when you bought, in percent.
    public func yieldAtPurchase(calendar: Calendar = .current) -> Decimal? {
        guard let pricePaid, let purchaseDate, let maturityDate, purchaseDate < maturityDate else { return nil }
        return BondMath.yield(
            cleanPrice: pricePaid.doubleValue, couponRate: couponRate.doubleValue,
            settlement: purchaseDate, maturity: maturityDate, calendar: calendar
        ).map { Decimal($0 * 100).rounded(places: 3) }
    }
}

extension Decimal {
    var doubleValue: Double { NSDecimalNumber(decimal: self).doubleValue }

    func rounded(places: Int) -> Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, places, .plain)
        return result
    }
}
