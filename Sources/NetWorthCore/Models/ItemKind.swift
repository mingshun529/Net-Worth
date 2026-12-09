import Foundation

/// Every type of thing you can track. Each case matches one model type
/// (StockHolding, BondHolding, CashAccount, Debt).
///
/// To add a new type later: add a case here, create a model that conforms
/// to `PortfolioItem`, and add an array for it in `Portfolio`.
public enum ItemKind: String, CaseIterable, Codable, Identifiable {
    case stock
    case bond
    case cash
    case debt

    public var id: String { rawValue }

    public var section: PortfolioSection {
        switch self {
        case .stock, .bond: .investments
        case .cash: .cash
        case .debt: .debts
        }
    }

    /// Plural name, used for the sidebar and screen titles.
    public var title: String {
        switch self {
        case .stock: "Stocks"
        case .bond: "Bonds"
        case .cash: "Cash accounts"
        case .debt: "Debts"
        }
    }

    /// Singular name, used for buttons like "Add stock".
    public var singularTitle: String {
        switch self {
        case .stock: "Stock"
        case .bond: "Bond"
        case .cash: "Cash account"
        case .debt: "Debt"
        }
    }
}
