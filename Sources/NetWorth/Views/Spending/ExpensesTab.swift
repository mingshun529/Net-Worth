import SwiftUI
import NetWorthCore

/// One month's expenses, newest first, with search and filters.
struct ExpensesTab: View {
    @EnvironmentObject private var store: PortfolioStore
    let month: SpendingMonth
    let onAdd: () -> Void
    let onEdit: (Expense) -> Void

    @State private var selection = Set<UUID>()
    @State private var search = ""
    /// Nil = all categories.
    @State private var categoryFilter: UUID?
    /// Nil = both currencies.
    @State private var currencyFilter: SpendingCurrency?
    @State private var confirmingDelete: Set<UUID>?

    private var spending: Spending { store.spending }
    private var monthExpenses: [Expense] { spending.expenses(in: month) }

    private var rows: [Expense] {
        let query = search.trimmingCharacters(in: .whitespaces)
        return monthExpenses.filter { expense in
            (categoryFilter == nil || expense.categoryID == categoryFilter)
                && (currencyFilter == nil || expense.currency == currencyFilter)
                && (query.isEmpty
                    || expense.note.localizedCaseInsensitiveContains(query)
                    || spending.category(id: expense.categoryID).name.localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        Group {
            if monthExpenses.isEmpty {
                ContentUnavailableView {
                    Label("Log your spending", systemImage: "receipt")
                } description: {
                    Text("Add what you spend in SGD or MYR to see where your money goes each month.")
                } actions: {
                    Button("Add expense", action: onAdd)
                        .buttonStyle(.borderedProminent)
                }
            } else {
                VStack(spacing: 0) {
                    filterBar
                    table
                    totalsBar
                }
            }
        }
        .searchable(text: $search, placement: .toolbar, prompt: "Search notes or categories")
        .onChange(of: month) { selection = [] }
        .confirmationDialog(deleteTitle, isPresented: Binding(
            get: { confirmingDelete != nil },
            set: { if !$0 { confirmingDelete = nil } }
        )) {
            Button("Delete", role: .destructive) {
                store.deleteExpenses(ids: confirmingDelete ?? [])
                selection = []
            }
        } message: {
            Text("This can't be undone.")
        }
    }

    private var deleteTitle: String {
        let count = confirmingDelete?.count ?? 0
        return count == 1 ? "Delete this expense?" : "Delete \(count) expenses?"
    }

    private var filterBar: some View {
        HStack(spacing: 12) {
            Picker("Category", selection: $categoryFilter) {
                Text("All categories").tag(UUID?.none)
                Divider()
                ForEach(spending.categories) { category in
                    Label(category.name, systemImage: category.icon).tag(UUID?.some(category.id))
                }
            }
            .fixedSize()
            Picker("Currency", selection: $currencyFilter) {
                Text("SGD and MYR").tag(SpendingCurrency?.none)
                ForEach(SpendingCurrency.allCases) { Text($0.code).tag(SpendingCurrency?.some($0)) }
            }
            .fixedSize()
            if categoryFilter != nil || currencyFilter != nil {
                Button("Clear") {
                    categoryFilter = nil
                    currencyFilter = nil
                }
                .buttonStyle(.link)
            }
            Spacer()
        }
        .labelsHidden()
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var table: some View {
        Table(rows, selection: $selection) {
            TableColumn("Date") { expense in
                Text(expense.date.formatted(.dateTime.day().month(.abbreviated)))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .width(min: 60, ideal: 70, max: 90)
            TableColumn("Expense") { expense in
                let category = spending.category(id: expense.categoryID)
                HStack(spacing: 8) {
                    CategoryIcon(category: category)
                    NameCell(name: expense.note.isEmpty ? category.name : expense.note,
                             detail: expense.note.isEmpty ? "" : category.name)
                }
            }
            .width(min: 180, ideal: 280)
            TableColumn("Amount") { expense in
                Text(expense.amount.money(expense.currency))
                    .monospacedDigit()
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 90, ideal: 110)
            TableColumn("In MYR") { expense in
                MYRCell(expense: expense)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 90, ideal: 110)
        }
        .itemTableActions(
            selection: selection,
            onEdit: { id in if let expense = spending.expenses.first(where: { $0.id == id }) { onEdit(expense) } },
            onDelete: { ids in if !ids.isEmpty { confirmingDelete = ids } }
        )
    }

    /// "12 expenses · S$2,340.00 · RM1,215.00" for what's shown.
    private var totalsBar: some View {
        let shown = rows
        let parts = SpendingCurrency.allCases.compactMap { currency -> String? in
            let amounts = shown.filter { $0.currency == currency }.map(\.amount)
            guard !amounts.isEmpty else { return nil }
            return amounts.reduce(0, +).money(currency)
        }
        return HStack {
            Text(([shown.count == 1 ? "1 expense" : "\(shown.count) expenses"] + parts).joined(separator: " · "))
                .monospacedDigit()
            Spacer()
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

/// The amount in ringgit: "≈" while the rate is today's estimate,
/// "—" while there's no rate yet.
private struct MYRCell: View {
    let expense: Expense

    var body: some View {
        if expense.currency == .myr {
            Text(expense.amount.money(.myr)).monospacedDigit().foregroundStyle(.secondary)
        } else if let myr = expense.amountInMYR {
            Text((expense.rateIsEstimate ? "≈ " : "") + myr.money(.myr))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .help(rateHelp)
        } else {
            Text("—")
                .foregroundStyle(.tertiary)
                .help("Waiting for the SGD → MYR rate. It's added when you're online.")
        }
    }

    private var rateHelp: String {
        let rate = expense.rateToMYR.map { "S$1 = RM\($0.formatted(.number.precision(.fractionLength(4))))" } ?? ""
        return expense.rateIsEstimate
            ? "\(rate), the latest rate. Replaced by the day's closing rate once the day is over."
            : "\(rate) on \(expense.date.formatted(date: .abbreviated, time: .omitted))"
    }
}
