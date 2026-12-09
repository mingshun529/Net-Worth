import SwiftUI
import NetWorthCore

/// Bonds: value from Treasury rates, price vs what you paid, yield,
/// yearly interest, next coupon and maturity.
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
            VStack(spacing: 0) {
                table
                BondPricingNote()
            }
        }
        .sheet(item: $editing) { BondForm(bond: $0) }
    }

    private var table: some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Name", value: \.name) { NameCell(name: $0.name) }
                .width(min: 160, ideal: 240)
            TableColumn("Value", value: \.amount) { Text($0.amount.currency).monospacedDigit().fontWeight(.medium) }
            TableColumn("Price", value: \.sortPrice) { bond in
                VStack(alignment: .leading, spacing: 1) {
                    Text(bond.marketPrice.map(\.bondPrice) ?? "—").monospacedDigit()
                    if let paid = bond.pricePaid {
                        Text("paid \(paid.bondPrice)").font(.caption).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
            }
            TableColumn("Gain", value: \.sortGain) { bond in
                if let gain = bond.priceGain { PnLText(amount: gain) } else { Text("—").foregroundStyle(.secondary) }
            }
            TableColumn("Yield", value: \.sortYield) { bond in
                Text(bond.marketYield.map(\.ratePercent) ?? "—").monospacedDigit()
            }
            TableColumn("Interest / year", value: \.annualIncome) { bond in
                VStack(alignment: .leading, spacing: 1) {
                    Text(bond.annualIncome.currency).monospacedDigit()
                    Text("\(bond.couponRate.ratePercent) coupon").font(.caption).foregroundStyle(.secondary)
                }
            }
            TableColumn("Next coupon", value: \.sortNextCoupon) { bond in
                if let next = bond.nextCouponDate(after: .now) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(next.formatted(date: .abbreviated, time: .omitted))
                        Text(bond.couponPayment.currency).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                    }
                } else {
                    Text("—").foregroundStyle(.secondary)
                }
            }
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
}

/// "Treasuries valued from US Treasury rates of Dec 8, 2026."
private struct BondPricingNote: View {
    @EnvironmentObject private var store: PortfolioStore

    var body: some View {
        if !store.portfolio.treasuryBonds.isEmpty {
            HStack(spacing: 6) {
                Image(systemName: store.bondPriceFailure == nil ? "building.columns" : "exclamationmark.triangle")
                Text(text)
                Spacer()
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    private var text: String {
        if let failure = store.bondPriceFailure {
            return "Couldn't load Treasury rates: \(failure)"
        }
        guard let curve = store.yieldCurve else { return "Loading US Treasury rates…" }
        return "Treasuries are valued from US Treasury market rates of "
            + "\(curve.date.formatted(date: .abbreviated, time: .omitted)). "
            + "Price is per 100 of face value; Value includes interest earned since the last coupon."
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

    private var hasPurchaseDate: Binding<Bool> {
        Binding(
            get: { draft.purchaseDate != nil },
            set: { draft.purchaseDate = $0 ? (draft.purchaseDate ?? .now) : nil }
        )
    }

    private var purchaseDate: Binding<Date> {
        Binding(get: { draft.purchaseDate ?? .now }, set: { draft.purchaseDate = $0 })
    }

    private var treasuryPricing: Binding<Bool> {
        Binding(get: { draft.usesTreasuryPricing }, set: { draft.pricedFromTreasuryRates = $0 })
    }

    private var faceValue: Binding<Decimal> {
        Binding(get: { draft.faceValue ?? 0 }, set: { draft.faceValue = $0 > 0 ? $0 : nil })
    }

    private var pricePaid: Binding<Decimal?> {
        Binding(get: { draft.pricePaid }, set: { draft.pricePaid = $0 })
    }

    /// The draft as it will look once saved: priced from today's rates.
    private var preview: BondHolding {
        let saved = draft.normalized()
        guard let curve = store.yieldCurve else { return saved }
        return BondPricer.priced(saved, with: curve, on: .now)
    }

    var body: some View {
        let isNew = !store.contains(id: draft.id)
        let bond = preview
        FormSheet(
            title: isNew ? "Add bond" : "Edit bond",
            isNew: isNew,
            problem: draft.validationProblems.first,
            onSave: { store.save(draft) },
            onDelete: { store.delete(ids: [draft.id]) }
        ) {
            Section {
                TextField("Name", text: $draft.name, prompt: Text("US Treasury 2.25% Aug 2027"))
                Toggle("US Treasury (value from market rates)", isOn: treasuryPricing)
                TextField("Face value (USD)", value: faceValue, format: .lenientNumber,
                          prompt: Text("1500"))
                TextField("Coupon rate (%)", value: $draft.couponRate, format: .lenientNumber)
                if draft.usesTreasuryPricing {
                    DatePicker("Matures on", selection: maturity, displayedComponents: .date)
                } else {
                    Toggle("Has a maturity date", isOn: hasMaturity)
                    if draft.maturityDate != nil {
                        DatePicker("Matures on", selection: maturity, displayedComponents: .date)
                    }
                    TextField("Value today (USD)", value: $draft.amount, format: .lenientNumber)
                }
            } footer: {
                if draft.usesTreasuryPricing {
                    Text("Face value is what you get back at maturity, as shown by your broker (often called Amount or Nominal).")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section {
                TextField("Price paid (per 100)", value: pricePaid, format: .bondPrice, prompt: Text("98 9/32"))
                Toggle("I know when I bought it", isOn: hasPurchaseDate)
                if draft.purchaseDate != nil {
                    DatePicker("Bought on", selection: purchaseDate, displayedComponents: .date)
                }
            } header: {
                Text("Your purchase")
            } footer: {
                Text("You can type the price like your broker shows it: 98 9/32 or 98.28125.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            BondSummary(bond: bond)
        }
    }
}

/// The numbers worked out for a bond, shown at the bottom of its form.
private struct BondSummary: View {
    let bond: BondHolding

    var body: some View {
        Section("Worked out") {
            if let price = bond.marketPrice, bond.usesTreasuryPricing {
                LabeledContent("Price today", value: price.bondPrice)
                LabeledContent("Value today", value: bond.amount.currency)
            }
            if let cost = bond.cost {
                LabeledContent("You paid", value: cost.currency)
            }
            if let gain = bond.priceGain {
                LabeledContent("Gain on price") { PnLText(amount: gain) }
            }
            if let received = bond.couponsReceived(asOf: .now) {
                LabeledContent("Interest received") { PnLText(amount: received) }
            }
            if let atMaturity = bond.gainAtMaturity {
                LabeledContent("Price gain if held to maturity") { PnLText(amount: atMaturity) }
            }
            LabeledContent("Interest per year", value: bond.annualIncome.currency)
            if let next = bond.nextCouponDate(after: .now) {
                LabeledContent("Next coupon",
                               value: "\(bond.couponPayment.currency) on \(next.formatted(date: .abbreviated, time: .omitted))")
            }
            if let yield = bond.marketYield {
                LabeledContent("Yield to maturity, buying today", value: yield.ratePercent)
            }
            if let locked = bond.yieldAtPurchase() {
                LabeledContent("Yield you locked in", value: locked.ratePercent)
            }
        }
    }
}

extension Decimal {
    /// A bond price with up to 4 decimals: 98.4429.
    var bondPrice: String {
        formatted(.number.precision(.fractionLength(2...4)).locale(Locale(identifier: "en_US")))
    }
}

// Sort keys for table columns (optional values can't be sorted directly).
extension BondHolding {
    var sortPrice: Decimal { marketPrice ?? -1 }
    var sortGain: Decimal { priceGain ?? Decimal(Int.min) }
    var sortYield: Decimal { marketYield ?? -1 }
    var sortNextCoupon: Date { nextCouponDate(after: .now) ?? .distantFuture }
}
