import Foundation
import Testing
@testable import NetWorthCore

/// Checks the monthly numbers, the usual month, insights and chart bars.
struct SpendingAnalysisTests {
    private let rent = SpendingCategory.defaults[0]
    private let food = SpendingCategory.defaults[1]
    private let transport = SpendingCategory.defaults[2]
    private let others = SpendingCategory.others

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Singapore")!
        return calendar
    }

    private func day(_ month: Int, _ day: Int, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private let december = SpendingMonth(year: 2026, month: 12)
    private var today: Date { day(12, 14) }

    private func sgd(_ amount: Decimal, _ category: SpendingCategory, _ date: Date, rate: Decimal? = 3) -> Expense {
        Expense(date: date, amount: amount, currency: .sgd, categoryID: category.id, rateToMYR: rate)
    }

    /// Jul–Nov: Rent 1200 and Food 450 every month; in November also
    /// Transport 150 (Nov 5) + 120 (Nov 20) and Others 100 (Nov 3).
    /// December so far (to the 14th): Rent 1200, Food 620, Transport 210.
    private func sample() -> Spending {
        var spending = Spending()
        for month in 7...11 {
            spending.save(sgd(1200, rent, day(month, 1)), calendar: calendar)
            spending.save(sgd(450, food, day(month, 10)), calendar: calendar)
        }
        spending.save(sgd(150, transport, day(11, 5)), calendar: calendar)
        spending.save(sgd(120, transport, day(11, 20)), calendar: calendar)
        spending.save(sgd(100, others, day(11, 3)), calendar: calendar)

        spending.save(sgd(1200, rent, day(12, 1)), calendar: calendar)
        spending.save(sgd(400, food, day(12, 3)), calendar: calendar)
        spending.save(sgd(220, food, day(12, 12)), calendar: calendar)
        spending.save(sgd(210, transport, day(12, 8)), calendar: calendar)
        return spending
    }

    @Test func monthsWrapAroundYears() {
        let january = SpendingMonth(year: 2027, month: 1)

        #expect(january.adding(months: -1) == december)
        #expect(SpendingMonth(year: 2026, month: 13) == january)
        #expect(SpendingMonth(year: 2028, month: 2).numberOfDays(calendar: calendar) == 29)
        #expect(SpendingMonth(containing: day(12, 31), calendar: calendar) == december)
    }

    @Test func thisMonthTotalsAndPace() {
        let summary = sample().summary(for: december, scope: .only(.sgd), today: today, calendar: calendar)

        #expect(summary.total == 2030)
        #expect(summary.daysElapsed == 14)
        #expect(summary.daysInMonth == 31)
        #expect(!summary.isComplete)
        #expect(summary.dailyAverage == 145)
        #expect(summary.projectedTotal == 4495)
        #expect(summary.categories.map(\.category.name) == ["Rent", "Food", "Transport"])
    }

    @Test func usualMonthIsTheAverageOfEarlierMonthsWithSpending() {
        let summary = sample().summary(for: december, scope: .only(.sgd), today: today, calendar: calendar)
        let foodTotal = summary.categories[1]
        let transportTotal = summary.categories[2]

        // Jun is empty, so the usual month is Jul–Nov (5 months).
        #expect(summary.usualMonthCount == 5)
        #expect(summary.usualTotal == 1650 + Decimal(370) / 5)
        #expect(foodTotal.usual == 450)
        #expect(foodTotal.changeFromUsual == Decimal(170) / 450)
        #expect(transportTotal.usual == 54) // 270 once in 5 months
        #expect(!transportTotal.isNew)
    }

    @Test func insightsForThisMonth() {
        let summary = sample().summary(for: december, scope: .only(.sgd), today: today, calendar: calendar)
        let rentExpense = summary.insights.last

        #expect(summary.insights.count == 3)
        #expect(summary.insights[0] == .aboveUsual(food, amount: 620, usual: 450))
        // By Nov 14 you'd spent 100 on Others and 150 on Transport; this month
        // Others is 0 and Transport 210, so Others is the drop. Nov 20 isn't counted yet.
        #expect(summary.insights[1] == .belowLastMonth(others, amount: 0, lastMonth: 100))
        if case .largestExpense(let expense, let category)? = rentExpense {
            #expect(expense.amount == 1200)
            #expect(category == rent)
        } else {
            Issue.record("Expected the largest expense last")
        }
    }

    @Test func pastMonthIsCompleteAndComparesWholeMonths() {
        var spending = sample()
        spending.save(sgd(50, transport, day(12, 28)), calendar: calendar)
        let summary = spending.summary(for: december, scope: .only(.sgd), today: day(1, 2, year: 2027), calendar: calendar)

        #expect(summary.isComplete)
        #expect(summary.daysElapsed == 31)
        #expect(summary.projectedTotal == summary.total)
        // Whole November: Transport 270 vs 260 now, Others 100 vs 0. Others fell more.
        #expect(summary.insights.contains(.belowLastMonth(others, amount: 0, lastMonth: 100)))
    }

    @Test func scopesCountTheRightExpenses() {
        var spending = Spending()
        spending.save(sgd(10, food, day(12, 2)), calendar: calendar)                   // RM30
        spending.save(sgd(20, food, day(12, 13), rate: nil), calendar: calendar)       // no rate yet
        spending.save(Expense(date: day(12, 5), amount: 7, currency: .myr, categoryID: food.id), calendar: calendar)

        let sgd = spending.summary(for: december, scope: .only(.sgd), today: today, calendar: calendar)
        let myr = spending.summary(for: december, scope: .only(.myr), today: today, calendar: calendar)
        let all = spending.summary(for: december, scope: .totalInMYR, today: today, calendar: calendar)

        #expect(sgd.total == 30)
        #expect(myr.total == 7)
        #expect(all.total == 37)
        #expect(all.expensesWithoutRate == 1)
        #expect(sgd.expensesWithoutRate == 0)
    }

    @Test func firstMonthHasNothingToCompare() {
        var spending = Spending()
        spending.save(sgd(80, food, day(12, 2)), calendar: calendar)
        let summary = spending.summary(for: december, scope: .only(.sgd), today: today, calendar: calendar)

        #expect(summary.usualTotal == nil)
        #expect(summary.categories[0].usual == nil)
        #expect(summary.categories[0].changeFromUsual == nil)
        #expect(!summary.categories[0].isNew)
        #expect(summary.insights.count == 1) // only the largest expense
    }

    @Test func newCategoryIsMarkedNew() {
        var spending = sample()
        let shopping = SpendingCategory(name: "Shopping", color: .pink)
        spending.save(shopping)
        spending.save(sgd(190, shopping, day(12, 6)), calendar: calendar)
        let summary = spending.summary(for: december, scope: .only(.sgd), today: today, calendar: calendar)
        let total = summary.categories.first { $0.category.id == shopping.id }

        #expect(total?.isNew == true)
        #expect(total?.changeFromUsual == nil)
    }

    @Test func futureMonthHasNoPaceYet() {
        let summary = sample().summary(for: december.adding(months: 1), scope: .only(.sgd), today: today, calendar: calendar)

        #expect(summary.daysElapsed == 0)
        #expect(summary.dailyAverage == nil)
        #expect(summary.projectedTotal == nil)
        #expect(summary.total == 0)
    }

    @Test func barsAreOldestFirstInCategoryOrder() {
        let bars = sample().monthlyBars(endingWith: december, scope: .only(.sgd), calendar: calendar)

        #expect(bars.map(\.month.month) == [7, 8, 9, 10, 11, 12])
        #expect(bars[4].segments.map(\.category.name) == ["Rent", "Food", "Transport", "Others"])
        #expect(bars[4].total == 2020)
        #expect(bars[5].total == 2030)

        let myrBars = sample().monthlyBars(endingWith: december, scope: .only(.myr), calendar: calendar)
        #expect(myrBars.allSatisfy(\.segments.isEmpty))

        let inMYR = sample().monthlyBars(endingWith: december, scope: .totalInMYR, calendar: calendar)
        #expect(inMYR[5].total == 6090) // 2030 × 3
    }
}
