import Foundation

// The numbers behind the Spending summary: monthly totals, averages,
// per-category changes, the 6-month chart and the insights.
// All plain calculations on `Spending`, so the screens only display them.

/// Which spending to count: one currency as it is, or everything in ringgit.
public enum SpendingScope: Hashable, Sendable {
    case only(SpendingCurrency)
    case totalInMYR

    /// The currency the amounts are in.
    public var currency: SpendingCurrency {
        switch self {
        case .only(let currency): currency
        case .totalInMYR: .myr
        }
    }
}

/// A calendar month, e.g. December 2026.
public struct SpendingMonth: Hashable, Comparable, Sendable {
    public let year: Int
    public let month: Int

    public init(year: Int, month: Int) {
        // Normalise so month 13 is January of the next year, month 0 December before.
        let index = year * 12 + (month - 1)
        self.year = Int((Double(index) / 12).rounded(.down))
        self.month = index - self.year * 12 + 1
    }

    /// The month that contains `date`.
    public init(containing date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month], from: date)
        self.init(year: parts.year!, month: parts.month!)
    }

    public func adding(months: Int) -> SpendingMonth {
        SpendingMonth(year: year, month: month + months)
    }

    /// Midnight on the 1st.
    public func start(calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: 1))!
    }

    public func numberOfDays(calendar: Calendar = .current) -> Int {
        calendar.range(of: .day, in: .month, for: start(calendar: calendar))!.count
    }

    public static func < (lhs: SpendingMonth, rhs: SpendingMonth) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }
}

/// One category's spending in a month, compared with your usual month.
public struct CategoryTotal: Equatable, Sendable {
    public let category: SpendingCategory
    public let amount: Decimal
    /// Average for this category over your usual months (0 if you never
    /// spent on it then). Nil when there are no earlier months to compare.
    public let usual: Decimal?

    /// Change vs usual as a fraction (0.38 = 38% more). Nil when there's
    /// nothing to compare with, or the category is new (usual is 0).
    public var changeFromUsual: Decimal? {
        guard let usual, usual > 0 else { return nil }
        return (amount - usual) / usual
    }

    /// True when you spent on it this month but never in your usual months.
    public var isNew: Bool { usual == 0 && amount > 0 }
}

/// Something worth pointing out about a month.
public enum SpendingInsight: Equatable, Sendable {
    /// A category already 20%+ above your usual whole month.
    case aboveUsual(SpendingCategory, amount: Decimal, usual: Decimal)
    /// A category lower than last month (by the same day of the month,
    /// while the month isn't over).
    case belowLastMonth(SpendingCategory, amount: Decimal, lastMonth: Decimal)
    /// The single biggest expense.
    case largestExpense(Expense, category: SpendingCategory)
}

/// Everything the summary shows for one month.
public struct MonthSummary: Equatable, Sendable {
    public let month: SpendingMonth
    public let scope: SpendingScope
    public let total: Decimal
    /// Days of the month that have passed: all of them for a past month,
    /// up to today for this month, 0 for a future month.
    public let daysElapsed: Int
    public let daysInMonth: Int
    /// Categories you spent on, biggest first.
    public let categories: [CategoryTotal]
    /// Average total of the months used as "usual" (the last 6 before this
    /// one that have spending). Nil if there are none.
    public let usualTotal: Decimal?
    /// How many months `usualTotal` is the average of.
    public let usualMonthCount: Int
    /// Up to 3, most important first.
    public let insights: [SpendingInsight]
    /// SGD expenses left out of a Total in MYR because they have no rate yet.
    public let expensesWithoutRate: Int

    public var isComplete: Bool { daysElapsed == daysInMonth }

    public var dailyAverage: Decimal? {
        daysElapsed > 0 ? total / Decimal(daysElapsed) : nil
    }

    /// What the whole month comes to at this pace ("On track for").
    public var projectedTotal: Decimal? {
        dailyAverage.map { isComplete ? total : $0 * Decimal(daysInMonth) }
    }
}

/// One bar of the monthly chart: a month's total split by category.
public struct MonthBar: Equatable, Sendable {
    public struct Segment: Equatable, Sendable {
        public let category: SpendingCategory
        public let amount: Decimal
    }

    public let month: SpendingMonth
    /// In category order (Others last), only categories with spending.
    public let segments: [Segment]

    public var total: Decimal { segments.reduce(0) { $0 + $1.amount } }
}

extension Spending {
    /// How many earlier months make up "your usual month".
    public static let usualMonthsWindow = 6
    /// How far above usual a category must be to get an insight (20%).
    public static let aboveUsualThreshold = Decimal(string: "0.2")!

    /// The expense's amount counted in `scope`, or nil if it doesn't count
    /// (another currency, or an SGD expense without a rate yet).
    public func amount(of expense: Expense, in scope: SpendingScope) -> Decimal? {
        switch scope {
        case .only(let currency): expense.currency == currency ? expense.amount : nil
        case .totalInMYR: expense.amountInMYR
        }
    }

    /// The expenses in a month, newest first. With `throughDay`, only those
    /// up to the end of that day of the month.
    public func expenses(
        in month: SpendingMonth,
        throughDay: Int? = nil,
        calendar: Calendar = .current
    ) -> [Expense] {
        expenses.filter { expense in
            guard SpendingMonth(containing: expense.date, calendar: calendar) == month else { return false }
            guard let throughDay else { return true }
            return calendar.component(.day, from: expense.date) <= throughDay
        }
    }

    /// Spending per category id in a month.
    func totalsByCategory(
        in month: SpendingMonth,
        scope: SpendingScope,
        throughDay: Int? = nil,
        calendar: Calendar
    ) -> [UUID: Decimal] {
        var totals: [UUID: Decimal] = [:]
        for expense in expenses(in: month, throughDay: throughDay, calendar: calendar) {
            if let amount = amount(of: expense, in: scope) {
                totals[expense.categoryID, default: 0] += amount
            }
        }
        return totals
    }

    // MARK: Month summary

    public func summary(
        for month: SpendingMonth,
        scope: SpendingScope,
        today: Date,
        calendar: Calendar = .current
    ) -> MonthSummary {
        let thisMonth = SpendingMonth(containing: today, calendar: calendar)
        let daysInMonth = month.numberOfDays(calendar: calendar)
        let daysElapsed = month < thisMonth ? daysInMonth
            : month == thisMonth ? calendar.component(.day, from: today) : 0

        let totals = totalsByCategory(in: month, scope: scope, calendar: calendar)

        // Usual month: the last 6 months before this one that have spending.
        let usualMonths = (1...Self.usualMonthsWindow)
            .map { month.adding(months: -$0) }
            .map { totalsByCategory(in: $0, scope: scope, calendar: calendar) }
            .filter { !$0.isEmpty }
        let usualByCategory: [UUID: Decimal]? = usualMonths.isEmpty ? nil
            : usualMonths.reduce(into: [:]) { sums, totals in
                for (id, amount) in totals { sums[id, default: 0] += amount }
            }.mapValues { $0 / Decimal(usualMonths.count) }
        let usualTotal = usualByCategory.map { $0.values.reduce(0, +) }

        let categoryTotals = categories.enumerated()
            .compactMap { offset, category -> (Int, CategoryTotal)? in
                guard let amount = totals[category.id], amount > 0 else { return nil }
                let usual = usualByCategory.map { $0[category.id] ?? 0 }
                return (offset, CategoryTotal(category: category, amount: amount, usual: usual))
            }
            .sorted { ($0.1.amount, -$0.0) > ($1.1.amount, -$1.0) }
            .map(\.1)

        let withoutRate = scope == .totalInMYR
            ? expenses(in: month, calendar: calendar).filter { $0.currency != .myr && $0.rateToMYR == nil }.count
            : 0

        return MonthSummary(
            month: month,
            scope: scope,
            total: totals.values.reduce(0, +),
            daysElapsed: daysElapsed,
            daysInMonth: daysInMonth,
            categories: categoryTotals,
            usualTotal: usualTotal,
            usualMonthCount: usualMonths.count,
            insights: insights(
                month: month, scope: scope, categoryTotals: categoryTotals,
                isComplete: daysElapsed == daysInMonth, daysElapsed: daysElapsed, calendar: calendar
            ),
            expensesWithoutRate: withoutRate
        )
    }

    private func insights(
        month: SpendingMonth,
        scope: SpendingScope,
        categoryTotals: [CategoryTotal],
        isComplete: Bool,
        daysElapsed: Int,
        calendar: Calendar
    ) -> [SpendingInsight] {
        var insights: [SpendingInsight] = []

        // The category furthest above its usual whole month.
        let rise = categoryTotals
            .filter { ($0.changeFromUsual ?? 0) >= Self.aboveUsualThreshold }
            .max { $0.amount - ($0.usual ?? 0) < $1.amount - ($1.usual ?? 0) }
        if let rise, let usual = rise.usual {
            insights.append(.aboveUsual(rise.category, amount: rise.amount, usual: usual))
        }

        // The category that dropped most vs last month. While this month
        // isn't over, compare with last month up to the same day, so a
        // half-finished month doesn't look like saving.
        let lastMonthDay = isComplete ? nil : daysElapsed
        let lastMonth = totalsByCategory(in: month.adding(months: -1), scope: scope,
                                         throughDay: lastMonthDay, calendar: calendar)
        let thisMonth = Dictionary(uniqueKeysWithValues: categoryTotals.map { ($0.category.id, $0.amount) })
        let fall = categories
            .compactMap { category -> (SpendingCategory, Decimal, Decimal)? in
                guard let before = lastMonth[category.id], before > 0 else { return nil }
                let now = thisMonth[category.id] ?? 0
                return now < before ? (category, now, before) : nil
            }
            .max { $0.2 - $0.1 < $1.2 - $1.1 }
        if let (category, amount, before) = fall, daysElapsed > 0 {
            insights.append(.belowLastMonth(category, amount: amount, lastMonth: before))
        }

        // The biggest single expense.
        let largest = expenses(in: month, calendar: calendar)
            .compactMap { expense in amount(of: expense, in: scope).map { (expense, $0) } }
            .max { $0.1 < $1.1 }
        if let (expense, _) = largest {
            insights.append(.largestExpense(expense, category: category(id: expense.categoryID)))
        }

        return Array(insights.prefix(3))
    }

    // MARK: Chart

    /// One bar per month for the `count` months ending with `month`,
    /// oldest first. Months with no spending have no segments.
    public func monthlyBars(
        endingWith month: SpendingMonth,
        count: Int = Spending.usualMonthsWindow,
        scope: SpendingScope,
        calendar: Calendar = .current
    ) -> [MonthBar] {
        (0..<count).reversed().map { back in
            let barMonth = month.adding(months: -back)
            let totals = totalsByCategory(in: barMonth, scope: scope, calendar: calendar)
            let segments = categories.compactMap { category -> MonthBar.Segment? in
                guard let amount = totals[category.id], amount > 0 else { return nil }
                return MonthBar.Segment(category: category, amount: amount)
            }
            return MonthBar(month: barMonth, segments: segments)
        }
    }
}
