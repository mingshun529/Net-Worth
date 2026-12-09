import Foundation

/// The groups shown in the sidebar: Investments, Cash and Debts.
public enum PortfolioSection: String, CaseIterable, Codable, Identifiable {
    case investments
    case cash
    case debts

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .investments: "Investments"
        case .cash: "Cash"
        case .debts: "Debts"
        }
    }

    /// Debts reduce net worth. Everything else adds to it.
    public var isLiability: Bool { self == .debts }

    /// The kinds of items listed under this section, in sidebar order.
    public var kinds: [ItemKind] {
        ItemKind.allCases.filter { $0.section == self }
    }
}
