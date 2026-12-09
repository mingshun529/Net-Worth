import SwiftUI
import NetWorthCore

/// The row of big numbers at the top: net worth, investments, cash, debts.
struct SummaryCards: View {
    let portfolio: Portfolio
    /// Net worth change vs about 30 days ago. Nil until there's earlier history.
    let change: NetWorthChange?

    var body: some View {
        HStack(spacing: 12) {
            StatCard(title: "Net worth", value: portfolio.netWorth.compactCurrency) {
                changeLabel
            }
            StatCard(title: "Investments", value: portfolio.total(in: .investments).compactCurrency) {
                Text(shareLabel(portfolio.total(in: .investments)))
                    .foregroundStyle(.secondary)
            }
            StatCard(title: "Cash", value: portfolio.total(in: .cash).compactCurrency) {
                Text(shareLabel(portfolio.total(in: .cash)))
                    .foregroundStyle(.secondary)
            }
            StatCard(title: "Debts", value: portfolio.totalDebts.compactCurrency) {
                Text("\(portfolio.annualDebtInterest.compactCurrency) interest / year")
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var changeLabel: some View {
        if let change {
            let isUp = change.amount >= 0
            Label {
                Text("\(change.amount.signedCurrency) since \(change.since.formatted(.dateTime.month(.abbreviated).day()))")
            } icon: {
                Image(systemName: isUp ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
            }
            .foregroundStyle(change.amount == 0 ? .secondary : (isUp ? Color.green : Color.red))
        } else {
            Text("Change shows from tomorrow")
                .foregroundStyle(.secondary)
        }
    }

    private func shareLabel(_ amount: Decimal) -> String {
        guard let share = portfolio.shareOfAssets(amount) else { return " " }
        return "\(share.percent) of assets"
    }
}
