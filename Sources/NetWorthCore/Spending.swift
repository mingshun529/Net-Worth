import Foundation

/// What you spend, in SGD and MYR, and the categories you sort it into.
///
/// Kept apart from `Portfolio`: spending doesn't change your net worth.
/// All changes go through the methods here so the rules hold everywhere:
/// "Others" always exists and is last, and every expense has a category
/// that exists.
public struct Spending: Codable, Equatable {
    /// In the order you chose. "Others" is always last.
    public private(set) var categories: [SpendingCategory]
    /// Newest first.
    public internal(set) var expenses: [Expense]
    /// The last SGD → MYR rate downloaded, kept so new expenses get a
    /// rate even when you're offline. Nil until the first download.
    public internal(set) var latestRate: ExchangeRate?

    public init(
        categories: [SpendingCategory] = SpendingCategory.defaults,
        expenses: [Expense] = [],
        latestRate: ExchangeRate? = nil
    ) {
        self.categories = categories
        self.expenses = []
        self.latestRate = latestRate
        ensureOthersIsLast()
        for expense in expenses { save(expense) }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            categories: try container.decode([SpendingCategory].self, forKey: .categories),
            expenses: try container.decode([Expense].self, forKey: .expenses),
            latestRate: try container.decodeIfPresent(ExchangeRate.self, forKey: .latestRate)
        )
    }

    // MARK: Reading

    /// The category with this id, or Others if it doesn't exist.
    public func category(id: UUID) -> SpendingCategory {
        categories.first { $0.id == id } ?? .others
    }

    public var isEmpty: Bool { expenses.isEmpty }

    // MARK: Expenses

    /// Adds a new expense or updates the one with the same id.
    /// An expense in a category that doesn't exist goes to Others.
    /// Changing an expense's day or currency drops its locked-in rate, so
    /// the right day's rate is looked up again.
    public mutating func save(_ expense: Expense, calendar: Calendar = .current) {
        var expense = expense.normalized()
        if !categories.contains(where: { $0.id == expense.categoryID }) {
            expense.categoryID = SpendingCategory.othersID
        }
        if let old = expenses.first(where: { $0.id == expense.id }),
           old.currency != expense.currency || !calendar.isDate(old.date, inSameDayAs: expense.date),
           expense.currency != .myr, expense.rateToMYR == old.rateToMYR {
            expense.rateToMYR = nil
            expense.rateIsEstimate = false
        }
        expenses.removeAll { $0.id == expense.id }
        let index = expenses.firstIndex { $0.date < expense.date } ?? expenses.endIndex
        expenses.insert(expense, at: index)
    }

    public mutating func deleteExpenses(ids: Set<UUID>) {
        expenses.removeAll { ids.contains($0.id) }
    }

    // MARK: Categories

    /// Adds a new category (just before Others) or updates the one with the
    /// same id. Names are trimmed; an empty name is ignored.
    public mutating func save(_ category: SpendingCategory) {
        var category = category
        category.name = category.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !category.name.isEmpty else { return }

        if let index = categories.firstIndex(where: { $0.id == category.id }) {
            categories[index] = category
        } else {
            categories.insert(category, at: categories.endIndex - 1)
        }
    }

    /// Deletes a category and moves its expenses to Others.
    /// Others itself can't be deleted.
    public mutating func deleteCategory(id: UUID) {
        guard id != SpendingCategory.othersID else { return }
        categories.removeAll { $0.id == id }
        for index in expenses.indices where expenses[index].categoryID == id {
            expenses[index].categoryID = SpendingCategory.othersID
        }
    }

    /// Puts the categories in this order. Ids not listed keep their
    /// relative order after the listed ones; Others stays last.
    public mutating func reorderCategories(_ ids: [UUID]) {
        let position = Dictionary(ids.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        categories = categories.enumerated()
            .sorted { lhs, rhs in
                (position[lhs.element.id] ?? Int.max, lhs.offset) < (position[rhs.element.id] ?? Int.max, rhs.offset)
            }
            .map(\.element)
        ensureOthersIsLast()
    }

    // MARK: Helpers

    private mutating func ensureOthersIsLast() {
        let others = categories.first { $0.isOthers } ?? .others
        categories.removeAll { $0.isOthers }
        categories.append(others)
    }
}
