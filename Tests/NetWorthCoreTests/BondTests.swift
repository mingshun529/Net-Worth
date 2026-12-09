import Foundation
import Testing
@testable import NetWorthCore

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day))!
}

private func dec(_ text: String) -> Decimal { Decimal(string: text)! }

/// The Treasury curve on 8 Dec 2026 (part of it).
private let curve = YieldCurve(date: date(2026, 12, 8), points: [
    .init(years: 1.0 / 12, rate: 4.29),
    .init(years: 0.5, rate: 4.54),
    .init(years: 1, rate: 4.71),
    .init(years: 2, rate: 4.83),
])

/// A 2.25% Treasury maturing 15 Aug 2027, $1,500 face, bought at 98 9/32.
private func treasury(boughtOn: Date? = nil) -> BondHolding {
    BondHolding(name: "US Treasury 2.25% Aug 2027", amount: 0, couponRate: dec("2.25"),
                maturityDate: date(2027, 8, 15), faceValue: 1500, pricePaid: dec("98.28125"),
                purchaseDate: boughtOn, pricedFromTreasuryRates: true)
}

/// Checks bond prices, interest and the Treasury yield curve.
struct BondTests {
    @Test func interestUsesFaceValue() {
        let bond = treasury()

        #expect(bond.annualIncome == dec("33.75"))   // not 2.25% of today's value
        #expect(bond.couponPayment == dec("16.88"))
        #expect(bond.cost == dec("1474.22"))
        #expect(bond.gainAtMaturity == dec("25.78"))
    }

    @Test func couponDatesGoBackFromMaturity() {
        let bond = treasury()

        #expect(bond.nextCouponDate(after: date(2026, 12, 9), calendar: utc) == date(2027, 2, 15))
        #expect(bond.nextCouponDate(after: date(2027, 2, 15), calendar: utc) == date(2027, 8, 15))
        #expect(bond.nextCouponDate(after: date(2027, 8, 15), calendar: utc) == nil)
    }

    @Test func pricedFromCurveMatchesBroker() {
        let priced = BondPricer.priced(treasury(), with: curve, on: date(2026, 12, 9), calendar: utc)

        // Saxo showed 98 14/32 = 98.4375 and a value of about $1,487.
        let price = priced.marketPrice ?? 0
        #expect(abs(price - dec("98.4375")) < dec("0.02"))
        #expect(abs(priced.amount - 1487) < 1)
        #expect(priced.priceUpdatedAt == date(2026, 12, 9))
        #expect(abs((priced.priceGain ?? 0) - dec("2.42")) < dec("0.3"))
    }

    @Test func accruedInterestGrowsBetweenCoupons() {
        let maturity = date(2027, 8, 15)
        let onCoupon = BondMath.accruedInterest(couponRate: 2.25, settlement: date(2026, 8, 15),
                                                maturity: maturity, calendar: utc)
        let halfway = BondMath.accruedInterest(couponRate: 2.25, settlement: date(2026, 11, 15),
                                               maturity: maturity, calendar: utc)

        #expect(onCoupon == 0)
        #expect(abs(halfway - 0.5625) < 0.01) // about half of 1.125
    }

    @Test func yieldAndPriceAgree() throws {
        let settlement = date(2026, 12, 9), maturity = date(2027, 8, 15)
        let price = BondMath.cleanPrice(yield: 0.046, couponRate: 2.25, settlement: settlement,
                                        maturity: maturity, calendar: utc)
        let back = try #require(BondMath.yield(cleanPrice: price, couponRate: 2.25, settlement: settlement,
                                               maturity: maturity, calendar: utc))

        #expect(abs(back - 0.046) < 0.000001)
        // At par, yield equals the coupon.
        let par = try #require(BondMath.yield(cleanPrice: 100, couponRate: 4, settlement: date(2026, 2, 15),
                                              maturity: date(2030, 2, 15), calendar: utc))
        #expect(abs(par - 0.04) < 0.000001)
    }

    @Test func yieldAtPurchaseAndCouponsReceived() throws {
        let bond = treasury(boughtOn: date(2025, 10, 1))

        let ytm = try #require(bond.yieldAtPurchase(calendar: utc))
        #expect(ytm > 3 && ytm < 4) // bought below 100, so above the 2.25% coupon
        // Coupons on 15 Feb 2026 and 15 Aug 2026.
        #expect(bond.couponsReceived(asOf: date(2026, 12, 9), calendar: utc) == dec("33.76"))
        #expect(treasury().couponsReceived(asOf: date(2026, 12, 9), calendar: utc) == nil)
    }

    @Test func maturedBondIsWorthFaceValue() {
        let priced = BondPricer.priced(treasury(), with: curve, on: date(2027, 9, 1), calendar: utc)

        #expect(priced.amount == 1500)
        #expect(priced.marketPrice == 100)
    }

    @Test func manualBondsAreNotRepriced() {
        let corporate = BondHolding(name: "Corp", amount: 5000, couponRate: 5, maturityDate: date(2030, 1, 1))
        var portfolio = Portfolio(bonds: [corporate, treasury()])
        portfolio.applyYieldCurve(curve, on: date(2026, 12, 9), calendar: utc)

        #expect(portfolio.bonds[0] == corporate)
        #expect(portfolio.bonds[1].marketPrice != nil)
    }

    @Test func newTreasuryStartsAtWhatYouPaid() {
        #expect(treasury().normalized().amount == dec("1474.22"))
    }

    @Test func curveReadsBetweenPoints() throws {
        #expect(curve.rate(forYears: 0.01) == 4.29)
        #expect(curve.rate(forYears: 5) == 4.83)
        let mid = try #require(curve.rate(forYears: 0.75))
        #expect(abs(mid - 4.625) < 0.000001)
    }

    @Test func parsesTreasuryCSV() throws {
        let csv = """
        Date,"1 Mo","1.5 Month","2 Mo","3 Mo","6 Mo","1 Yr","2 Yr","30 Yr"
        12/08/2026,4.29,4.32,4.36,4.37,4.54,4.71,4.83,5.38
        12/07/2026,4.28,,4.36,4.37,4.54,4.68,4.79,5.37
        """
        let latest = try TreasuryYieldCurveProvider.parseCSV(csv)
        #expect(latest.points.count == 8)
        #expect(latest.points.first == .init(years: 1.0 / 12, rate: 4.29))
        #expect(latest.points[1].years == 0.125)
        #expect(latest.points.last == .init(years: 30, rate: 5.38))

        // Only days on or before the date asked for; empty cells skipped.
        let earlier = try TreasuryYieldCurveProvider.parseCSV(csv, onOrBefore: date(2026, 12, 7).addingTimeInterval(86_000))
        #expect(earlier.points.count == 7)
    }

    @Test func oldBondsStillLoad() throws {
        let json = """
        {"id": "6F9A2B4C-1D3E-4F5A-8B7C-9D0E1F2A3B4C", "name": "Old", "amount": 1487, "couponRate": 2.25}
        """
        let bond = try JSONDecoder().decode(BondHolding.self, from: Data(json.utf8))

        #expect(bond.faceValue == nil)
        #expect(!bond.usesTreasuryPricing)
        #expect(bond.annualIncome == dec("33.4575"))
    }
}

/// Checks typing bond prices in 32nds.
struct BondPriceFormatTests {
    @Test func acceptsThirtySeconds() throws {
        let format = BondPriceFormat()

        #expect(try format.parseStrategy.parse("98 9/32") == dec("98.28125"))
        #expect(try format.parseStrategy.parse("98-09") == dec("98.28125"))
        #expect(try format.parseStrategy.parse("98.28125") == dec("98.28125"))
        #expect(try format.parseStrategy.parse(" 101 ") == 101)
        #expect(throws: LenientNumberFormat.Strategy.InvalidNumber.self) {
            try format.parseStrategy.parse("abc")
        }
    }
}
