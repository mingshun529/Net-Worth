import Foundation

/// A bond, Treasury or similar fixed-income investment.
public struct BondHolding: PortfolioItem {
    public static var kind: ItemKind { .bond }
    public static var storage: WritableKeyPath<Portfolio, [BondHolding]> { \.bonds }

    public var id: UUID
    public var name: String
    /// Current value of the bond.
    public var amount: Decimal
    /// Yearly interest rate in percent (4.5 means 4.5%).
    public var couponRate: Decimal
    public var maturityDate: Date?

    public init(
        id: UUID = UUID(),
        name: String,
        amount: Decimal,
        couponRate: Decimal = 0,
        maturityDate: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.couponRate = couponRate
        self.maturityDate = maturityDate
    }

    public init() {
        self.init(name: "", amount: 0)
    }

    public var value: Decimal { amount }

    /// Interest paid per year.
    public var annualIncome: Decimal { amount * couponRate / 100 }

    /// Used to sort bonds with no maturity date last.
    public var maturitySortDate: Date { maturityDate ?? .distantFuture }
}
