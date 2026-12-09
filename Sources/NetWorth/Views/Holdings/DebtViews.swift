import SwiftUI
import NetWorthCore

/// Debts: amount owed, interest rate and yearly interest cost.
struct DebtListView: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var selection = Set<UUID>()
    @State private var sortOrder = [KeyPathComparator(\Debt.amountOwed, order: .reverse)]
    @State private var editing: Debt?

    private var rows: [Debt] {
        store.portfolio.debts.sorted(using: sortOrder)
    }

    var body: some View {
        ItemListScreen(kind: .debt, onAdd: { editing = Debt() }) {
            Table(rows, selection: $selection, sortOrder: $sortOrder) {
                TableColumn("Name", value: \.name) { NameCell(name: $0.name) }
                    .width(min: 160, ideal: 220)
                TableColumn("Type", value: \.debtType.title)
                TableColumn("Owed", value: \.amountOwed) {
                    Text($0.amountOwed.currency).monospacedDigit().fontWeight(.medium).foregroundStyle(.red)
                }
                TableColumn("Interest", value: \.interestRate) { Text($0.interestRate.ratePercent).monospacedDigit() }
                TableColumn("Cost / year", value: \.annualInterestCost) { Text($0.annualInterestCost.currency).monospacedDigit() }
            }
            .itemTableActions(
                selection: selection,
                onEdit: { id in editing = store.portfolio.debts.first { $0.id == id } },
                onDelete: store.delete
            )
        }
        .sheet(item: $editing) { DebtForm(debt: $0) }
    }
}

struct DebtForm: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var draft: Debt

    init(debt: Debt) {
        _draft = State(initialValue: debt)
    }

    var body: some View {
        let isNew = !store.contains(id: draft.id)
        FormSheet(
            title: isNew ? "Add debt" : "Edit debt",
            isNew: isNew,
            problem: draft.validationProblems.first,
            onSave: { store.save(draft) },
            onDelete: { store.delete(ids: [draft.id]) }
        ) {
            Picker("Type", selection: $draft.debtType) {
                ForEach(Debt.DebtType.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            TextField("Name", text: $draft.name, prompt: Text("Car loan"))
            TextField("Amount owed (USD)", value: $draft.amountOwed, format: .lenientNumber)
            TextField("Interest rate (%)", value: $draft.interestRate, format: .lenientNumber)
            Section {
                LabeledContent("Interest cost per year", value: draft.annualInterestCost.currency)
            }
        }
    }
}
