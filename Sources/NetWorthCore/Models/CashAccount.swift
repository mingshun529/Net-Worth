import Foundation

/// Money in a bank: checking, savings and similar accounts.
public struct CashAccount: PortfolioItem {
    public enum AccountType: String, Codable, CaseIterable {
        case checking
        case savings
        case other

        public var title: String {
            switch self {
            case .checking: "Checking"
            case .savings: "Savings"
            case .other: "Other"
            }
        }
    }

    public static var kind: ItemKind { .cash }
    public static var storage: WritableKeyPath<Portfolio, [CashAccount]> { \.cashAccounts }

    public var id: UUID
    public var name: String
    public var accountType: AccountType
    public var balance: Decimal
    /// Yearly interest rate in percent (APY).
    public var interestRate: Decimal

    public init(
        id: UUID = UUID(),
        name: String,
        accountType: AccountType = .savings,
        balance: Decimal,
        interestRate: Decimal = 0
    ) {
        self.id = id
        self.name = name
        self.accountType = accountType
        self.balance = balance
        self.interestRate = interestRate
    }

    public init() {
        self.init(name: "", balance: 0)
    }

    public var value: Decimal { balance }

    /// Interest earned per year.
    public var annualIncome: Decimal { balance * interestRate / 100 }
}
