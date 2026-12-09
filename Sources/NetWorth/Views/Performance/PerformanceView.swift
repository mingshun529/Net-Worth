import SwiftUI
import NetWorthCore

/// The Performance screen: P&L curve, stocks value vs money invested,
/// and net worth over time.
struct PerformanceView: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var range: ChartRange = .all

    private var points: [StockHistoryPoint] {
        guard let start = range.start(from: .now) else { return store.stockHistory }
        return store.stockHistory.filter { $0.date >= start }
    }

    private var snapshots: [NetWorthSnapshot] {
        guard let start = range.start(from: .now) else { return store.history.snapshots }
        return store.history.snapshots.filter { $0.date >= start }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Picker("Range", selection: $range) {
                        ForEach(ChartRange.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 320)

                    Spacer()

                    if store.isLoadingHistory {
                        ProgressView().controlSize(.small)
                        Text("Loading past prices…").foregroundStyle(.secondary)
                    } else if !store.historyFailures.isEmpty {
                        Label("No past prices for \(store.historyFailures.keys.sorted().joined(separator: ", "))",
                              systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                            .help("These stocks use their current price for past days.")
                    }
                }

                if store.stockHistory.isEmpty {
                    emptyState
                } else {
                    Panel(title: "Total return over time") {
                        rangeSummary
                    } content: {
                        TotalReturnChart(points: points)
                    }

                    Panel(title: "Stocks: market value vs money invested") {
                        ValueVsInvestedChart(points: points)
                    }
                }

                Panel(title: "Net worth") {
                    if snapshots.count < 2 {
                        Text(netWorthNote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
                    } else {
                        NetWorthChart(snapshots: snapshots)
                    }
                }
            }
            .padding(24)
        }
        .navigationTitle("Performance")
        .task { await store.loadStockHistory() }
    }

    /// "+$1,234 in 3M": what the total return changed by over the range.
    @ViewBuilder private var rangeSummary: some View {
        if let first = points.first, let last = points.last {
            let change = last.totalReturn - first.totalReturn
            HStack(spacing: 6) {
                PnLText(amount: change)
                Text(range == .all ? "since \(first.date.formatted(.dateTime.month(.abbreviated).year()))" : "in \(range.rawValue)")
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
        }
    }

    private var netWorthNote: String {
        let start = store.history.first?.date.formatted(date: .abbreviated, time: .omitted) ?? "today"
        return "Net worth includes cash, bonds and debts, which have no past prices, so this chart "
            + "builds up one day at a time from the snapshots the app saves. It started on \(start)."
    }

    @ViewBuilder private var emptyState: some View {
        if store.isLoadingHistory {
            ProgressView("Loading past prices…")
                .frame(maxWidth: .infinity, minHeight: 200)
        } else {
            ContentUnavailableView("No stock history yet", systemImage: "chart.xyaxis.line",
                                   description: Text("Add stocks with their trades to see your P&L over time."))
        }
    }
}

/// A small P&L curve for the Overview, linking to the Performance screen.
struct ReturnTrendPanel: View {
    let points: [StockHistoryPoint]
    let onOpen: () -> Void

    var body: some View {
        Panel(title: "Total return over time") {
            Button("Open Performance", action: onOpen)
                .buttonStyle(.link)
        } content: {
            TotalReturnChart(points: points, height: 130, interactive: false)
        }
    }
}
