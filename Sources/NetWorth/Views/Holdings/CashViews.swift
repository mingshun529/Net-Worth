import SwiftUI
import NetWorthCore

/// Cash accounts: balance, interest rate and yearly interest.
struct CashListView: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var selection = Set<UUID>()
    @State private var sortOrder = [KeyPathComparator(\CashAccount.balance, order: .reverse)]
    @State private var editing: CashAccount?

    private var rows: [CashAccount] {
        store.portfolio.cashAccounts.sorted(using: sortOrder)
    }

    var body: some View {
        ItemListScreen(kind: .cash, onAdd: { editing = CashAccount() }) {
            Table(rows, selection: $selection, sortOrder: $sortOrder) {
                TableColumn("Name", value: \.name) { NameCell(name: $0.name) }
                    .width(min: 160, ideal: 220)
                TableColumn("Type", value: \.accountType.title)
                TableColumn("Balance", value: \.balance) { Text($0.balance.currency).monospacedDigit().fontWeight(.medium) }
                TableColumn("Interest", value: \.interestRate) { Text($0.interestRate.ratePercent).monospacedDigit() }
                TableColumn("Income / year", value: \.annualIncome) { Text($0.annualIncome.currency).monospacedDigit() }
            }
            .itemTableActions(
                selection: selection,
                onEdit: { id in editing = store.portfolio.cashAccounts.first { $0.id == id } },
                onDelete: store.delete
            )
        }
        .sheet(item: $editing) { CashForm(account: $0) }
    }
}

struct CashForm: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var draft: CashAccount

    init(account: CashAccount) {
        _draft = State(initialValue: account)
    }

    var body: some View {
        let isNew = !store.contains(id: draft.id)
        FormSheet(
            title: isNew ? "Add cash account" : "Edit cash account",
            isNew: isNew,
            problem: draft.validationProblems.first,
            onSave: { store.save(draft) },
            onDelete: { store.delete(ids: [draft.id]) }
        ) {
            Picker("Type", selection: $draft.accountType) {
                ForEach(CashAccount.AccountType.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            TextField("Name", text: $draft.name, prompt: Text("High-yield savings"))
            TextField("Balance (USD)", value: $draft.balance, format: .lenientNumber)
            TextField("Interest rate / APY (%)", value: $draft.interestRate, format: .lenientNumber)
            Section {
                LabeledContent("Interest per year", value: draft.annualIncome.currency)
            }
        }
    }
}
