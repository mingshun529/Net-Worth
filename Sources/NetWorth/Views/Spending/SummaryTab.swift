import SwiftUI
import Charts
import NetWorthCore

/// The month at a glance: what you spent in SGD, MYR and in total,
/// a few insights, each category, and the last 6 months as stacked bars.
struct SummaryTab: View {
    @EnvironmentObject private var store: PortfolioStore
    @Binding var month: SpendingMonth
    let onAdd: () -> Void

    /// Which spending the insights, categories and chart show.
    @State private var scope: SpendingScope = .totalInMYR

    private var spending: Spending { store.spending }

    private func summary(_ scope: SpendingScope) -> MonthSummary {
        spending.summary(for: month, scope: scope, today: .now)
    }

    var body: some View {
        if spending.isEmpty {
            ContentUnavailableView {
                Label("Log your spending", systemImage: "receipt")
            } description: {
                Text("Add what you spend in SGD or MYR. Your monthly totals, insights and chart appear here.")
            } actions: {
                Button("Add expense", action: onAdd)
                    .buttonStyle(.borderedProminent)
            }
        } else {
            let shown = summary(scope)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    cards
                    ScopePicker(scope: $scope)
                    HStack(alignment: .top, spacing: 16) {
                        InsightsPanel(summary: shown)
                        CategoriesPanel(summary: shown)
                    }
                    MonthlyChartPanel(
                        bars: spending.monthlyBars(endingWith: month, scope: scope),
                        categories: spending.categories,
                        currency: scope.currency,
                        month: $month
                    )
                }
                .padding(24)
            }
        }
    }

    private var cards: some View {
        let sgd = summary(.only(.sgd))
        let myr = summary(.only(.myr))
        let total = summary(.totalInMYR)
        return HStack(spacing: 12) {
            StatCard(title: "Spent in SGD", value: sgd.total.money(.sgd, cents: false)) {
                PaceLine(summary: sgd)
            }
            StatCard(title: "Spent in MYR", value: myr.total.money(.myr, cents: false)) {
                PaceLine(summary: myr)
            }
            StatCard(title: "Total in MYR", value: total.total.money(.myr, cents: false)) {
                rateLine(total)
            }
        }
    }

    @ViewBuilder private func rateLine(_ total: MonthSummary) -> some View {
        if total.expensesWithoutRate > 0 {
            let count = total.expensesWithoutRate
            Label("\(count) SGD expense\(count == 1 ? "" : "s") not converted yet", systemImage: "clock")
                .foregroundStyle(.secondary)
                .help("Added once the SGD → MYR rate for that day is downloaded.")
        } else if let rate = spending.latestRate {
            Text("S$1 = RM\(rate.rate.formatted(.number.precision(.fractionLength(4)))) today")
                .foregroundStyle(.secondary)
                .help("Each SGD expense uses the closing rate of the day it was spent.")
        } else {
            Text("SGD converted at each day's rate").foregroundStyle(.secondary)
        }
    }
}

/// "On track for S$4,180 · S$167 a day" (this month) or "S$145 a day" (past months).
private struct PaceLine: View {
    let summary: MonthSummary

    var body: some View {
        let currency = summary.scope.currency
        if summary.total == 0 {
            Text(summary.daysElapsed == 0 ? " " : "Nothing yet").foregroundStyle(.secondary)
        } else if let daily = summary.dailyAverage {
            let perDay = "\(daily.money(currency, cents: false)) a day"
            if !summary.isComplete, let projected = summary.projectedTotal {
                Text("On track for \(projected.money(currency, cents: false)) · \(perDay)")
                    .foregroundStyle(.secondary)
                    .help("What the whole month comes to if you keep spending at this pace.")
            } else {
                Text(perDay).foregroundStyle(.secondary)
            }
        }
    }
}

/// SGD · MYR · Total in MYR.
private struct ScopePicker: View {
    @Binding var scope: SpendingScope

    var body: some View {
        HStack {
            Text(note)
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer()
            Picker("Show", selection: $scope) {
                Text("SGD").tag(SpendingScope.only(.sgd))
                Text("MYR").tag(SpendingScope.only(.myr))
                Text("Total in MYR").tag(SpendingScope.totalInMYR)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
    }

    private var note: String {
        switch scope {
        case .only(.sgd): "SGD spending only"
        case .only(.myr): "MYR spending only"
        case .totalInMYR: "Everything in ringgit, SGD at each day's rate"
        }
    }
}

// MARK: Insights

private struct InsightsPanel: View {
    let summary: MonthSummary

    private var monthName: String { summary.month.start().formatted(.dateTime.month(.wide)) }

    var body: some View {
        Panel(title: "\(monthName) at a glance") {
            if summary.insights.isEmpty {
                Text(summary.total == 0 ? "No spending here this month." : "Insights appear once you have an earlier month to compare with.")
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(summary.insights.enumerated()), id: \.offset) { index, insight in
                        if index > 0 { Divider() }
                        InsightRow(insight: insight, summary: summary)
                            .padding(.vertical, 8)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct InsightRow: View {
    let insight: SpendingInsight
    let summary: MonthSummary

    private var currency: SpendingCurrency { summary.scope.currency }
    private func money(_ amount: Decimal) -> String { amount.money(currency, cents: false) }
    private var lastMonthName: String {
        summary.month.adding(months: -1).start().formatted(.dateTime.month(.wide))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var icon: String {
        switch insight {
        case .aboveUsual: "arrow.up.right"
        case .belowLastMonth: "arrow.down.right"
        case .largestExpense: "receipt"
        }
    }

    private var tint: Color {
        switch insight {
        case .aboveUsual: .red
        case .belowLastMonth: .green
        case .largestExpense: .secondary
        }
    }

    private var title: String {
        switch insight {
        case .aboveUsual(let category, let amount, let usual):
            let change = usual > 0 ? (amount - usual) / usual : 0
            return "\(category.name) is up \(change.percent) vs your usual month"
        case .belowLastMonth(let category, let amount, let lastMonth):
            return "\(category.name) is down \(money(lastMonth - amount)) vs \(lastMonthName)"
        case .largestExpense(let expense, let category):
            let name = expense.note.isEmpty ? category.name : expense.note
            return "Largest expense: \(name)"
        }
    }

    private var detail: String {
        switch insight {
        case .aboveUsual(_, let amount, let usual):
            let spent = summary.isComplete ? "this month" : "so far"
            return "\(money(amount)) \(spent); you usually spend \(money(usual)) in a whole month"
        case .belowLastMonth(_, let amount, let lastMonth):
            return summary.isComplete
                ? "\(money(amount)) this month, \(money(lastMonth)) in \(lastMonthName)"
                : "\(money(amount)) so far; by this day in \(lastMonthName) it was \(money(lastMonth))"
        case .largestExpense(let expense, let category):
            let amount = expense.amount.money(expense.currency)
            return "\(amount) · \(category.name) · \(expense.date.formatted(.dateTime.day().month(.abbreviated)))"
        }
    }
}

// MARK: Categories

private struct CategoriesPanel: View {
    let summary: MonthSummary

    var body: some View {
        Panel(title: "By category") {
            if summary.categories.isEmpty {
                Text("No spending here this month.").foregroundStyle(.secondary)
            } else {
                let largest = summary.categories.map(\.amount).max() ?? 1
                VStack(spacing: 10) {
                    ForEach(summary.categories, id: \.category.id) { total in
                        CategoryRow(total: total, largest: largest, currency: summary.scope.currency,
                                    monthIsOver: summary.isComplete)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct CategoryRow: View {
    let total: CategoryTotal
    let largest: Decimal
    let currency: SpendingCurrency
    /// While the month is running, a lower amount than usual says nothing
    /// yet (half a month vs a whole one), so only rises are shown.
    let monthIsOver: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                CategoryIcon(category: total.category)
                Text(total.category.name)
                Spacer()
                Text(total.amount.money(currency, cents: false)).monospacedDigit()
                change
                    .frame(width: 56, alignment: .trailing)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15))
                    Capsule().fill(total.category.tint)
                        .frame(width: proxy.size.width * share)
                }
            }
            .frame(height: 5)
        }
    }

    private var share: CGFloat {
        largest > 0 ? CGFloat((total.amount / largest).doubleValue) : 0
    }

    @ViewBuilder private var change: some View {
        if total.isNew {
            Text("new").foregroundStyle(.secondary)
                .help("You didn't spend on this in your usual months.")
        } else if let change = total.changeFromUsual, let usual = total.usual {
            if abs(change.doubleValue) < 0.005 {
                Text("same").foregroundStyle(.secondary)
            } else if change < 0 && !monthIsOver {
                Text("")
                    .help("Usually \(usual.money(currency, cents: false)) a month. Compared once the month is over.")
            } else {
                Text(change.signedPercent)
                    .monospacedDigit()
                    .foregroundStyle(change > 0 ? Color.red : Color.green)
                    .help("Usually \(usual.money(currency, cents: false)) a month")
            }
        } else {
            Text("")
        }
    }
}

// MARK: Chart

/// One bar per month, split into a colour per category. Hover for the
/// numbers; click a bar to open that month.
private struct MonthlyChartPanel: View {
    let bars: [MonthBar]
    let categories: [SpendingCategory]
    let currency: SpendingCurrency
    @Binding var month: SpendingMonth

    @State private var hovered: String?

    private struct Piece: Identifiable {
        let month: SpendingMonth
        let label: String
        let category: SpendingCategory
        let amount: Double
        var id: String { "\(label)-\(category.id)" }
    }

    private func label(_ month: SpendingMonth) -> String {
        month.start().formatted(.dateTime.month(.abbreviated))
    }

    private var pieces: [Piece] {
        bars.flatMap { bar in
            bar.segments.map { Piece(month: bar.month, label: label(bar.month), category: $0.category, amount: $0.amount.doubleValue) }
        }
    }

    /// Categories that appear in the chart, in your order (for colours and legend).
    private var shownCategories: [SpendingCategory] {
        let ids = Set(pieces.map(\.category.id))
        return categories.filter { ids.contains($0.id) }
    }

    private var hoveredBar: MonthBar? {
        guard let hovered else { return nil }
        return bars.first { label($0.month) == hovered }
    }

    var body: some View {
        Panel(title: "Last 6 months") {
            Text(hoverText)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        } content: {
            if pieces.isEmpty {
                Text("No spending in these months yet.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                Chart(pieces) { piece in
                    BarMark(
                        x: .value("Month", piece.label),
                        y: .value("Spent", piece.amount),
                        width: .ratio(0.55)
                    )
                    .foregroundStyle(by: .value("Category", piece.category.name))
                    .opacity(piece.month == month || piece.label == hovered ? 1 : 0.55)
                }
                .chartXScale(domain: bars.map { label($0.month) })
                .chartForegroundStyleScale(
                    domain: shownCategories.map(\.name),
                    range: shownCategories.map(\.tint)
                )
                .chartLegend(position: .bottom, alignment: .leading, spacing: 12)
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text(Decimal(amount).money(currency, cents: false))
                            }
                        }
                    }
                }
                .chartXSelection(value: $hovered)
                .chartOverlay { proxy in
                    // Click a bar to open that month.
                    GeometryReader { geometry in
                        Rectangle().fill(.clear).contentShape(Rectangle())
                            .onTapGesture { location in
                                guard let frame = proxy.plotFrame else { return }
                                let x = location.x - geometry[frame].origin.x
                                if let picked: String = proxy.value(atX: x),
                                   let bar = bars.first(where: { label($0.month) == picked }) {
                                    month = bar.month
                                }
                            }
                    }
                }
                .frame(height: 220)
            }
        }
    }

    /// "Nov: RM6,890 · Rent RM3,960, Food RM2,045" while hovering a bar.
    private var hoverText: String {
        guard let bar = hoveredBar else { return "Hover a bar for details, click to open that month" }
        let name = bar.month.start().formatted(.dateTime.month(.wide))
        guard bar.total > 0 else { return "\(name): nothing" }
        let split = bar.segments
            .map { "\($0.category.name) \($0.amount.money(currency, cents: false))" }
            .joined(separator: ", ")
        return "\(name): \(bar.total.money(currency, cents: false)) · \(split)"
    }
}
