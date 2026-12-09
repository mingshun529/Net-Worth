import SwiftUI
import NetWorthCore

/// Bonds: value, coupon rate, yearly income and maturity date.
struct BondListView: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var selection = Set<UUID>()
    @State private var sortOrder = [KeyPathComparator(\BondHolding.maturitySortDate)]
    @State private var editing: BondHolding?

    private var rows: [BondHolding] {
        store.portfolio.bonds.sorted(using: sortOrder)
    }

    var body: some View {
        ItemListScreen(kind: .bond, onAdd: { editing = BondHolding() }) {
            Table(rows, selection: $selection, sortOrder: $sortOrder) {
                TableColumn("Name", value: \.name) { NameCell(name: $0.name) }
                    .width(min: 160, ideal: 220)
                TableColumn("Value", value: \.amount) { Text($0.amount.currency).monospacedDigit().fontWeight(.medium) }
                TableColumn("Coupon", value: \.couponRate) { Text($0.couponRate.ratePercent).monospacedDigit() }
                TableColumn("Income / year", value: \.annualIncome) { Text($0.annualIncome.currency).monospacedDigit() }
                TableColumn("Matures", value: \.maturitySortDate) { bond in
                    Text(bond.maturityDate?.formatted(date: .abbreviated, time: .omitted) ?? "—")
                }
            }
            .itemTableActions(
                selection: selection,
                onEdit: { id in editing = store.portfolio.bonds.first { $0.id == id } },
                onDelete: store.delete
            )
        }
        .sheet(item: $editing) { BondForm(bond: $0) }
    }
}

struct BondForm: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var draft: BondHolding

    init(bond: BondHolding) {
        _draft = State(initialValue: bond)
    }

    private var hasMaturity: Binding<Bool> {
        Binding(
            get: { draft.maturityDate != nil },
            set: { on in
                draft.maturityDate = on
                    ? (draft.maturityDate ?? Calendar.current.date(byAdding: .year, value: 5, to: .now))
                    : nil
            }
        )
    }

    private var maturity: Binding<Date> {
        Binding(get: { draft.maturityDate ?? .now }, set: { draft.maturityDate = $0 })
    }

    var body: some View {
        let isNew = !store.contains(id: draft.id)
        FormSheet(
            title: isNew ? "Add bond" : "Edit bond",
            isNew: isNew,
            problem: draft.validationProblems.first,
            onSave: { store.save(draft) },
            onDelete: { store.delete(ids: [draft.id]) }
        ) {
            TextField("Name", text: $draft.name, prompt: Text("US Treasury 2030"))
            TextField("Value (USD)", value: $draft.amount, format: .lenientNumber)
            TextField("Coupon rate (%)", value: $draft.couponRate, format: .lenientNumber)
            Toggle("Has a maturity date", isOn: hasMaturity)
            if draft.maturityDate != nil {
                DatePicker("Matures on", selection: maturity, displayedComponents: .date)
            }
            Section {
                LabeledContent("Interest per year", value: draft.annualIncome.currency)
            }
        }
    }
}
