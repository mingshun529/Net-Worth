import Foundation

/// What every tracked item has in common: stocks, bonds, cash and debts.
///
/// This protocol is the shared "interface". Code that only needs a name and
/// a value (totals, the sidebar) works with any item without knowing its type.
public protocol PortfolioItem: Identifiable, Codable, Hashable where ID == UUID {
    /// Which kind this type is (stock, bond, ...).
    static var kind: ItemKind { get }

    /// Where items of this type are stored inside `Portfolio`.
    /// This lets `Portfolio` add or update any type with one method.
    static var storage: WritableKeyPath<Portfolio, [Self]> { get }

    var id: UUID { get }
    var name: String { get set }

    /// What it's worth today. Always positive, including debts
    /// (use `netWorthContribution` for the signed amount).
    var value: Decimal { get }

    /// A blank item, used by the "Add" form.
    init()

    /// A cleaned-up copy (trimmed spaces, etc.), used before saving.
    func normalized() -> Self
}

extension PortfolioItem {
    public var kind: ItemKind { Self.kind }
    public var section: PortfolioSection { Self.kind.section }

    /// The amount this item adds to net worth. Debts count as negative.
    public var netWorthContribution: Decimal {
        section.isLiability ? -value : value
    }

    /// An item needs a name before it can be saved.
    public var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Default clean-up: trim spaces around the name.
    public func normalized() -> Self {
        var copy = self
        copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return copy
    }
}

extension Sequence {
    /// Adds up a money amount for every element, e.g. `stocks.sum { $0.value }`.
    func sum(_ amount: (Element) -> Decimal) -> Decimal {
        reduce(Decimal.zero) { $0 + amount($1) }
    }
}
