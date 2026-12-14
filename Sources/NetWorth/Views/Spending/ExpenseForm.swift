import SwiftUI
import NetWorthCore

/// Add or edit one expense: currency, amount, date, category and a note.
struct ExpenseForm: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var draft: Expense
    /// The category being made with "New" (shows the category form).
    @State private var newCategory: SpendingCategory?
    /// Called after saving, with what was saved.
    let onSaved: (Expense) -> Void

    init(expense: Expense, onSaved: @escaping (Expense) -> Void = { _ in }) {
        _draft = State(initialValue: expense)
        self.onSaved = onSaved
    }

    private var isNew: Bool { !store.spending.expenses.contains { $0.id == draft.id } }

    /// The amount for the text field: empty (showing the "0.00" hint)
    /// until you type one, rather than a 0 you'd have to delete first.
    private var amount: Binding<Decimal?> {
        Binding(
            get: { draft.amount == 0 ? nil : draft.amount },
            set: { draft.amount = $0 ?? 0 }
        )
    }

    private var problem: String? {
        draft.amount > 0 ? nil : "Enter an amount"
    }

    var body: some View {
        FormSheet(
            title: isNew ? "Add expense" : "Edit expense",
            isNew: isNew,
            problem: problem,
            onSave: {
                store.saveExpense(draft)
                onSaved(draft)
            },
            onDelete: { store.deleteExpenses(ids: [draft.id]) }
        ) {
            Picker("Currency", selection: $draft.currency) {
                ForEach(SpendingCurrency.allCases) { Text($0.code).tag($0) }
            }
            .pickerStyle(.segmented)
            TextField("Amount (\(draft.currency.symbol))", value: amount, format: .lenientNumber, prompt: Text("0.00"))
            DatePicker("Date", selection: $draft.date, in: ...Date.now.endOfDay, displayedComponents: .date)
            TextField("Note", text: $draft.note, prompt: Text("Grab to airport"))

            Section("Category") {
                CategoryChips(selection: $draft.categoryID, onNew: {
                    newCategory = SpendingCategory(name: "", icon: "tag.fill", color: nextColor)
                })
            }

            if draft.currency == .sgd, draft.amount > 0, let rate = store.spending.latestRate {
                Section {
                    LabeledContent("In ringgit", value: "≈ " + (draft.amount * rate.rate).money(.myr))
                } footer: {
                    Text("At today's rate, S$1 = RM\(rate.rate.formatted(.number.precision(.fractionLength(4)))). Past days use that day's closing rate.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        // A rate belongs to one currency: switching looks it up again
        // (otherwise an MYR expense's 1.0 would stick to SGD).
        .onChange(of: draft.currency) {
            draft.rateToMYR = nil
            draft.rateIsEstimate = false
        }
        .sheet(item: $newCategory) { category in
            CategoryForm(category: category) { saved in draft.categoryID = saved.id }
        }
    }

    /// A colour not used yet, so new categories stand apart in charts.
    private var nextColor: SpendingCategory.Color {
        let used = Set(store.spending.categories.map(\.color))
        return SpendingCategory.Color.allCases.first { !used.contains($0) } ?? .purple
    }
}

/// Every category as a button; the chosen one is filled in. "New" at the end.
private struct CategoryChips: View {
    @EnvironmentObject private var store: PortfolioStore
    @Binding var selection: UUID
    let onNew: () -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 6)], alignment: .leading, spacing: 6) {
            ForEach(store.spending.categories) { category in
                let isOn = category.id == selection
                Button { selection = category.id } label: {
                    Label(category.name, systemImage: category.icon)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .foregroundStyle(isOn ? category.tint : .primary)
                        .background(isOn ? category.tint.opacity(0.15) : .clear, in: Capsule())
                        .overlay(Capsule().stroke(isOn ? category.tint : Color(nsColor: .separatorColor)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            Button(action: onNew) {
                Label("New", systemImage: "plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .foregroundStyle(.secondary)
                    .overlay(Capsule().stroke(style: StrokeStyle(lineWidth: 1, dash: [3])).foregroundStyle(.secondary))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .help("New category")
        }
        .padding(.vertical, 2)
    }
}

private extension Date {
    /// The last moment of this day, so "today" can be picked.
    var endOfDay: Date {
        Calendar.current.date(byAdding: DateComponents(day: 1, second: -1), to: Calendar.current.startOfDay(for: self)) ?? self
    }
}
