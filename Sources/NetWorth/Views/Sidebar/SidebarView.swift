import SwiftUI
import NetWorthCore

/// Left column: Overview, then one group per section with a row per kind.
/// Built from `PortfolioSection` and `ItemKind`, so new kinds appear automatically.
struct SidebarView: View {
    @EnvironmentObject private var store: PortfolioStore
    @Binding var selection: SidebarDestination?

    var body: some View {
        List(selection: $selection) {
            Label("Overview", systemImage: "square.grid.2x2")
                .tag(SidebarDestination.overview)
            Label("Performance", systemImage: "chart.xyaxis.line")
                .tag(SidebarDestination.performance)

            ForEach(PortfolioSection.allCases) { section in
                Section(section.title) {
                    ForEach(section.kinds) { kind in
                        SidebarRow(kind: kind, total: store.portfolio.total(of: kind))
                            .tag(SidebarDestination.list(kind))
                    }
                }
            }

            Section("Budget") {
                HStack {
                    Label("Spending", systemImage: "cart")
                    Spacer()
                    if thisMonthSpending > 0 {
                        Text(thisMonthSpending.money(.myr, cents: false))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .help("Spent this month, in ringgit")
                    }
                }
                .tag(SidebarDestination.spending)
            }
        }
        .navigationSplitViewColumnWidth(min: 210, ideal: 240)
    }

    /// This month's spending, SGD converted to ringgit.
    private var thisMonthSpending: Decimal {
        store.spending.summary(for: SpendingMonth(containing: .now), scope: .totalInMYR, today: .now).total
    }
}

private struct SidebarRow: View {
    let kind: ItemKind
    let total: Decimal

    var body: some View {
        HStack {
            Label(kind.title, systemImage: kind.iconName)
            Spacer()
            if total != 0 {
                Text((kind.section.isLiability ? -total : total).compactCurrency)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }
}
