import Foundation

/// Money you owe: mortgage, loans, credit cards.
public struct Debt: PortfolioItem {
    public enum DebtType: String, Codable, CaseIterable {
        case mortgage
        case loan
        case creditCard
        case other

        public var title: String {
            switch self {
            case .mortgage: "Mortgage"
            case .loan: "Loan"
            case .creditCard: "Credit card"
            case .other: "Other"
            }
        }
    }

    public static var kind: ItemKind { .debt }
    public static var storage: WritableKeyPath<Portfolio, [Debt]> { \.debts }

    public var id: UUID
    public var name: String
    public var debtType: DebtType
    public var amountOwed: Decimal
    /// Yearly interest rate in percent.
    public var interestRate: Decimal

    public init(
        id: UUID = UUID(),
        name: String,
        debtType: DebtType = .loan,
        amountOwed: Decimal,
        interestRate: Decimal = 0
    ) {
        self.id = id
        self.name = name
        self.debtType = debtType
        self.amountOwed = amountOwed
        self.interestRate = interestRate
    }

    public init() {
        self.init(name: "", amountOwed: 0)
    }

    /// Positive amount owed. It's subtracted from net worth.
    public var value: Decimal { amountOwed }

    /// Interest you pay per year.
    public var annualInterestCost: Decimal { amountOwed * interestRate / 100 }
}
