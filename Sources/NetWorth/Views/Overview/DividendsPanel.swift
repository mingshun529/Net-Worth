import SwiftUI
import NetWorthCore

/// Dividends received (after tax), this year's total, tax withheld,
/// and the ones you've qualified for that haven't been paid yet.
struct DividendsPanel: View {
    let portfolio: Portfolio
    let upcoming: [UpcomingDividend]

    private var year: Int { Calendar.current.component(.year, from: .now) }
    private var taxPercent: String { portfolio.effectiveDividendTaxRate.percent }

    var body: some View {
        Panel(title: "Dividends") {
            Text("after \(taxPercent) tax")
                .font(.caption)
                .foregroundStyle(.secondary)
        } content: {
            LabeledContent("Received") { PnLText(amount: portfolio.stockDividends) }
            LabeledContent("In \(String(year))") { PnLText(amount: portfolio.stockDividends(inYear: year)) }
            LabeledContent("Tax withheld") {
                Text(portfolio.stockDividendTax.currency).monospacedDigit().foregroundStyle(.secondary)
            }

            if !upcoming.isEmpty {
                Divider()
                Text("Coming soon")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                ForEach(upcoming) { dividend in
                    LabeledContent {
                        Text(dividend.netAmount.currency).monospacedDigit()
                    } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(dividend.ticker)
                            Text("Ex-date \(dividend.exDate.formatted(date: .abbreviated, time: .omitted))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}
