import SwiftUI
import NetWorthCore

/// Interest earned vs paid, and the next bonds to mature.
struct InterestPanel: View {
    let portfolio: Portfolio

    private var maturities: [BondHolding] {
        portfolio.upcomingMaturities(after: .now, limit: 3)
    }

    var body: some View {
        Panel(title: "Interest") {
            LabeledContent("Earned per year") {
                Text(portfolio.annualInterestIncome.currency).monospacedDigit()
            }
            LabeledContent("Paid on debts per year") {
                Text(portfolio.annualDebtInterest.currency).monospacedDigit()
            }
            LabeledContent("Net per month") {
                PnLText(amount: portfolio.netAnnualInterest / 12)
            }

            if !maturities.isEmpty {
                Divider()
                Text("Next bonds to mature")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                ForEach(maturities) { bond in
                    LabeledContent {
                        Text(bond.principal.compactCurrency).monospacedDigit()
                    } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(bond.name).lineLimit(1)
                            if let date = bond.maturityDate {
                                Text(date.formatted(date: .abbreviated, time: .omitted))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }
}
