import Foundation
import Testing
@testable import NetWorthCore

/// Checks the rules for expenses and spending categories.
struct SpendingTests {
    private let food = SpendingCategory.defaults[1].id
    private func day(_ n: Int) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + Double(n) * 86_400) }

    @Test func startsWithDefaultCategoriesAndOthersLast() {
        let spending = Spending()

        #expect(spending.categories.map(\.name) == ["Rent", "Food", "Transport", "Others"])
        #expect(spending.categories.last?.isOthers == true)
        #expect(spending.isEmpty)
    }

    @Test func expensesAreNewestFirstAndSavingAgainUpdates() {
        var spending = Spending()
        let old = Expense(date: day(1), amount: 10, currency: .sgd, categoryID: food)
        var new = Expense(date: day(5), amount: 20, currency: .myr, categoryID: food)

        spending.save(old)
        spending.save(new)
        #expect(spending.expenses.map(\.id) == [new.id, old.id])

        new.amount = 25
        new.date = day(0)
        spending.save(new)
        #expect(spending.expenses.count == 2)
        #expect(spending.expenses.map(\.id) == [old.id, new.id])
        #expect(spending.expenses.last?.amount == 25)
    }

    @Test func myrRateIsAlwaysOneAndSgdWaitsForARate() {
        var spending = Spending()
        spending.save(Expense(amount: 50, currency: .myr, note: "  Groceries  ", rateToMYR: 3))
        spending.save(Expense(amount: 10, currency: .sgd))

        let myr = spending.expenses.first { $0.currency == .myr }
        let sgd = spending.expenses.first { $0.currency == .sgd }
        #expect(myr?.rateToMYR == 1)
        #expect(myr?.amountInMYR == 50)
        #expect(myr?.note == "Groceries")
        #expect(sgd?.amountInMYR == nil)
        #expect(Expense(amount: 10, currency: .sgd, rateToMYR: Decimal(string: "3.3")).amountInMYR == 33)
    }

    @Test func expenseInUnknownCategoryGoesToOthers() {
        var spending = Spending()
        spending.save(Expense(amount: 5, currency: .sgd, categoryID: UUID()))

        #expect(spending.expenses.first?.categoryID == SpendingCategory.othersID)
    }

    @Test func newCategoryGoesBeforeOthersAndEmptyNameIsIgnored() {
        var spending = Spending()
        spending.save(SpendingCategory(name: "  Shopping ", icon: "bag.fill", color: .pink))
        spending.save(SpendingCategory(name: "   "))

        #expect(spending.categories.map(\.name) == ["Rent", "Food", "Transport", "Shopping", "Others"])
    }

    @Test func deletingACategoryMovesItsExpensesToOthers() {
        var spending = Spending()
        spending.save(Expense(amount: 12, currency: .sgd, categoryID: food))
        spending.deleteCategory(id: food)

        #expect(!spending.categories.contains { $0.id == food })
        #expect(spending.expenses.count == 1)
        #expect(spending.expenses.first?.categoryID == SpendingCategory.othersID)
    }

    @Test func othersCantBeDeletedOrMovedFromLast() {
        var spending = Spending()
        spending.deleteCategory(id: SpendingCategory.othersID)
        #expect(spending.categories.last?.isOthers == true)

        let ids = spending.categories.map(\.id)
        spending.reorderCategories([SpendingCategory.othersID, ids[2], ids[0]])
        #expect(spending.categories.map(\.name) == ["Transport", "Rent", "Food", "Others"])
    }

    @Test func savesAndLoadsTheSame() throws {
        var spending = Spending()
        spending.save(SpendingCategory(name: "Shopping", color: .pink))
        spending.save(Expense(date: day(2), amount: Decimal(string: "32.5")!, currency: .sgd,
                              categoryID: food, note: "Dinner", rateToMYR: Decimal(string: "3.325")))

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let loaded = try decoder.decode(Spending.self, from: encoder.encode(spending))

        #expect(loaded == spending)
    }
}
