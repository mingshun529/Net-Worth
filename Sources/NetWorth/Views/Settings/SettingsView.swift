import SwiftUI
import NetWorthCore

/// The app's Settings window (Net Worth → Settings…, or ⌘,).
struct SettingsView: View {
    @EnvironmentObject private var store: PortfolioStore

    /// Common withholding rates on US dividends.
    private let taxRates: [(title: String, rate: Decimal)] = [
        ("0% (no tax withheld)", 0),
        ("10%", Decimal(string: "0.1")!),
        ("15% (common tax-treaty rate)", Decimal(string: "0.15")!),
        ("30% (no tax treaty)", Decimal(string: "0.3")!),
    ]

    var body: some View {
        Form {
            Section {
                Picker("Tax withheld", selection: Binding(
                    get: { store.portfolio.effectiveDividendTaxRate },
                    set: { store.setDividendTaxRate($0) }
                )) {
                    ForEach(taxRates, id: \.rate) { option in
                        Text(option.title).tag(option.rate)
                    }
                }
                Text("Dividends are added automatically from each stock's dividend history and the shares you held. They're counted after this tax, which is what reaches your account.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Dividends")
            }

            Section {
                Picker("Cost method", selection: Binding(
                    get: { store.portfolio.costBasisMethod },
                    set: { store.setCostBasisMethod($0) }
                )) {
                    ForEach(CostBasisMethod.allCases, id: \.self) { method in
                        Text(method.title).tag(method)
                    }
                }
                Text("How the cost of sold shares is worked out. It changes realized vs unrealized P&L, not the total.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Stocks")
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }
}
