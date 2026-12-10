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

    /// The benchmarks switched on, cut to the same range as `points`.
    private var benchmarkLines: [BenchmarkLine] {
        let start = range.start(from: .now)
        return store.shownBenchmarkLines.map { line in
            BenchmarkLine(benchmark: line.benchmark,
                          points: start.map { s in line.points.filter { $0.date >= s } } ?? line.points)
        }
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
                        CompareToggles()
                    } content: {
                        let lines = benchmarkLines
                        ReturnComparison(points: points, benchmarks: lines, range: range)
                        TotalReturnChart(points: points, benchmarks: lines)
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
    var benchmarks: [BenchmarkLine] = []
    let onOpen: () -> Void

    var body: some View {
        Panel(title: "Total return over time") {
            Button("Open Performance", action: onOpen)
                .buttonStyle(.link)
        } content: {
            TotalReturnChart(points: points, benchmarks: benchmarks, height: 130, interactive: false)
        }
    }
}

/// "Compare: ☑ S&P 500 ☑ Nasdaq 100". Remembered in your data file.
private struct CompareToggles: View {
    @EnvironmentObject private var store: PortfolioStore

    var body: some View {
        HStack(spacing: 12) {
            Text("Compare:").foregroundStyle(.secondary)
            ForEach(Benchmark.allCases) { benchmark in
                Toggle(benchmark.title, isOn: Binding(
                    get: { store.portfolio.effectiveBenchmarks.contains(benchmark) },
                    set: { store.setBenchmark(benchmark, shown: $0) }
                ))
                .toggleStyle(.checkbox)
                .help("Show what the same money, bought and sold on the same days, would have made in \(benchmark.ticker).")
            }
        }
        .font(.callout)
    }
}

/// "You +$2,217 · S&P 500 +$1,249 (you're $968 ahead) · ..." over the range.
private struct ReturnComparison: View {
    let points: [StockHistoryPoint]
    let benchmarks: [BenchmarkLine]
    let range: ChartRange

    var body: some View {
        if let first = points.first, let last = points.last {
            let yours = last.totalReturn - first.totalReturn
            HStack(spacing: 18) {
                item(title: "You", color: .accentColor, amount: yours)
                ForEach(benchmarks) { line in
                    if let theirs = change(line) {
                        let gap = yours - theirs
                        HStack(spacing: 6) {
                            item(title: line.benchmark.title, color: line.benchmark.color, amount: theirs)
                            Text(gap >= 0 ? "you're \(gap.currency) ahead" : "you're \((-gap).currency) behind")
                                .foregroundStyle(gap >= 0 ? .green : .red)
                        }
                    }
                }
                Spacer()
                Text(range == .all ? "since \(first.date.formatted(.dateTime.month(.abbreviated).year()))" : "in \(range.rawValue)")
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
        }
    }

    /// The benchmark's return over the same range.
    private func change(_ line: BenchmarkLine) -> Decimal? {
        guard let first = line.points.first, let last = line.points.last else { return nil }
        // Before your first trade in the range there's nothing to compare.
        return last.totalReturn - (first.date == points.first?.date ? first.totalReturn : 0)
    }

    private func item(title: String, color: Color, amount: Decimal) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).foregroundStyle(.secondary)
            PnLText(amount: amount)
        }
    }
}

extension PortfolioStore {
    /// The benchmarks switched on that have prices loaded.
    var shownBenchmarkLines: [BenchmarkLine] {
        portfolio.effectiveBenchmarks.compactMap { benchmark in
            guard let points = benchmarkHistory[benchmark], !points.isEmpty else { return nil }
            return BenchmarkLine(benchmark: benchmark, points: points)
        }
    }
}
