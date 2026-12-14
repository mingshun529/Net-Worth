import SwiftUI
import NetWorthCore

/// The Spending section: a month picker, then a Summary or Expenses tab.
struct SpendingScreen: View {
    enum Tab: String, CaseIterable, Identifiable {
        case summary = "Summary"
        case expenses = "Expenses"
        var id: Self { self }
    }

    @EnvironmentObject private var store: PortfolioStore
    @State private var tab: Tab = .expenses
    @State private var month = SpendingMonth(containing: .now)
    /// The expense being added or edited (shows the form).
    @State private var editing: Expense?
    @State private var showingCategories = false
    /// The currency used last, so the next expense starts with it.
    @AppStorage("lastSpendingCurrency") private var lastCurrency = SpendingCurrency.sgd.rawValue

    var body: some View {
        VStack(spacing: 0) {
            MonthHeader(month: $month)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
            Divider()
            switch tab {
            case .summary:
                SummaryPlaceholder()
            case .expenses:
                ExpensesTab(month: month, onAdd: addExpense, onEdit: { editing = $0 })
            }
        }
        .navigationTitle("Spending")
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("View", selection: $tab) {
                    ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            ToolbarItem {
                Menu {
                    Button("Edit categories…") { showingCategories = true }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
                .help("More")
            }
            ToolbarItem {
                Button(action: addExpense) {
                    Label("Add expense", systemImage: "plus")
                }
                .help("Add expense (⌘N)")
            }
        }
        .focusedSceneValue(\.addExpense, addExpense)
        .sheet(item: $editing) { expense in
            ExpenseForm(expense: expense) { saved in
                lastCurrency = saved.currency.rawValue
                // Show the month the expense was saved in.
                month = SpendingMonth(containing: saved.date)
            }
        }
        .sheet(isPresented: $showingCategories) { CategoriesSheet() }
    }

    /// Opens the form for a new expense: today if this month is shown,
    /// otherwise the 1st of the month you're looking at.
    private func addExpense() {
        let thisMonth = SpendingMonth(containing: .now)
        let date = month == thisMonth ? Date.now : month.start()
        editing = Expense(
            date: date,
            amount: 0,
            currency: SpendingCurrency(rawValue: lastCurrency) ?? .sgd,
            categoryID: store.spending.categories.first?.id ?? SpendingCategory.othersID
        )
    }
}

/// "‹ December 2026 ›", plus a button back to this month.
private struct MonthHeader: View {
    @Binding var month: SpendingMonth

    private var thisMonth: SpendingMonth { SpendingMonth(containing: .now) }

    var body: some View {
        HStack(spacing: 8) {
            Button { month = month.adding(months: -1) } label: { Image(systemName: "chevron.left") }
                .help("Previous month")
            Text(month.start().formatted(.dateTime.month(.wide).year()))
                .font(.title2.weight(.semibold))
                .frame(minWidth: 170)
            Button { month = month.adding(months: 1) } label: { Image(systemName: "chevron.right") }
                .help("Next month")
                .disabled(month >= thisMonth)
            if month != thisMonth {
                Button("This month") { month = thisMonth }
                    .controlSize(.small)
            }
            Spacer()
        }
        .buttonStyle(.borderless)
    }
}

/// Stand-in until the Summary tab is built (Step 17).
private struct SummaryPlaceholder: View {
    var body: some View {
        ContentUnavailableView(
            "Summary is on its way",
            systemImage: "chart.bar.xaxis",
            description: Text("Totals, insights and the monthly chart come in the next update. Log expenses in the Expenses tab for now.")
        )
    }
}

// MARK: ⌘N

struct AddExpenseKey: FocusedValueKey {
    typealias Value = () -> Void
}

extension FocusedValues {
    /// Set while the Spending screen is shown; ⌘N calls it.
    var addExpense: (() -> Void)? {
        get { self[AddExpenseKey.self] }
        set { self[AddExpenseKey.self] = newValue }
    }
}

/// File ▸ New Expense (⌘N). Only enabled on the Spending screen.
struct AddExpenseCommand: View {
    @FocusedValue(\.addExpense) private var addExpense

    var body: some View {
        Button("New Expense") { addExpense?() }
            .keyboardShortcut("n", modifiers: .command)
            .disabled(addExpense == nil)
    }
}
