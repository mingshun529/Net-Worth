import Foundation

/// Everything you own and owe, plus all the totals.
///
/// All money math lives here (and in the item models), never in the screens.
/// Fixing or changing a calculation means editing one place.
public struct Portfolio: Codable, Equatable {
    public var stocks: [StockHolding]
    public var bonds: [BondHolding]
    public var cashAccounts: [CashAccount]
    public var debts: [Debt]
    /// How the cost of sold shares is worked out. FIFO matches most brokers.
    public var costBasisMethod: CostBasisMethod
    /// Tax withheld on dividends (0.3 = 30%). Nil means the default, 30%:
    /// the US rate for investors outside the US without a tax treaty.
    /// Optional so files saved before this setting still load.
    public var dividendTaxRate: Decimal?
    /// Index funds shown next to your return on the Performance charts.
    /// Nil means both (see `effectiveBenchmarks`). Optional for older files.
    public var comparedBenchmarks: [Benchmark]?

    public static let defaultDividendTaxRate = Decimal(string: "0.3")!

    /// The tax rate in use (the default when not set).
    public var effectiveDividendTaxRate: Decimal { dividendTaxRate ?? Self.defaultDividendTaxRate }

    public init(
        stocks: [StockHolding] = [],
        bonds: [BondHolding] = [],
        cashAccounts: [CashAccount] = [],
        debts: [Debt] = [],
        costBasisMethod: CostBasisMethod = .fifo
    ) {
        self.stocks = stocks
        self.bonds = bonds
        self.cashAccounts = cashAccounts
        self.debts = debts
        self.costBasisMethod = costBasisMethod
    }

    // MARK: Reading

    /// All items of one kind, as the shared `PortfolioItem` type.
    public func items(of kind: ItemKind) -> [any PortfolioItem] {
        switch kind {
        case .stock: stocks
        case .bond: bonds
        case .cash: cashAccounts
        case .debt: debts
        }
    }

    public var isEmpty: Bool {
        ItemKind.allCases.allSatisfy { items(of: $0).isEmpty }
    }

    public func contains(id: UUID) -> Bool {
        ItemKind.allCases.contains { kind in items(of: kind).contains { $0.id == id } }
    }

    // MARK: Totals

    /// Total value of one kind (always positive, debts included).
    public func total(of kind: ItemKind) -> Decimal {
        items(of: kind).sum { $0.value }
    }

    /// Total value of one sidebar section (always positive).
    /// (Named `in:` rather than `of:` so `.cash` can't mean both the section and the kind.)
    public func total(in section: PortfolioSection) -> Decimal {
        section.kinds.sum { total(of: $0) }
    }

    public var totalAssets: Decimal {
        PortfolioSection.allCases.filter { !$0.isLiability }.sum { total(in: $0) }
    }

    public var totalDebts: Decimal {
        PortfolioSection.allCases.filter { $0.isLiability }.sum { total(in: $0) }
    }

    public var netWorth: Decimal { totalAssets - totalDebts }

    // Stock P&L (realized, unrealized, total return) is in Portfolio+Stocks.swift.

    // MARK: Interest

    /// Interest you earn per year from bonds and cash.
    public var annualInterestIncome: Decimal {
        bonds.sum { $0.annualIncome } + cashAccounts.sum { $0.annualIncome }
    }

    // MARK: Changing

    /// Adds a new item, or replaces the existing one with the same id.
    /// Works for every item type thanks to `PortfolioItem.storage`.
    public mutating func upsert<Item: PortfolioItem>(_ item: Item) {
        let list = Item.storage
        if let index = self[keyPath: list].firstIndex(where: { $0.id == item.id }) {
            self[keyPath: list][index] = item
        } else {
            self[keyPath: list].append(item)
        }
    }

    /// Removes the items with these ids, whatever their type.
    public mutating func remove(ids: Set<UUID>) {
        stocks.removeAll { ids.contains($0.id) }
        bonds.removeAll { ids.contains($0.id) }
        cashAccounts.removeAll { ids.contains($0.id) }
        debts.removeAll { ids.contains($0.id) }
    }
}
