import SwiftUI
import Charts
import NetWorthCore

/// Time ranges for the charts.
enum ChartRange: String, CaseIterable, Identifiable {
    case month = "1M"
    case threeMonths = "3M"
    case sixMonths = "6M"
    case yearToDate = "YTD"
    case year = "1Y"
    case all = "All"

    var id: String { rawValue }

    /// The first day shown, or nil for everything.
    func start(from now: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .month: calendar.date(byAdding: .month, value: -1, to: now)
        case .threeMonths: calendar.date(byAdding: .month, value: -3, to: now)
        case .sixMonths: calendar.date(byAdding: .month, value: -6, to: now)
        case .yearToDate: calendar.date(from: calendar.dateComponents([.year], from: now))
        case .year: calendar.date(byAdding: .year, value: -1, to: now)
        case .all: nil
        }
    }
}

/// One benchmark's line on the chart.
struct BenchmarkLine: Identifiable {
    let benchmark: Benchmark
    let points: [BenchmarkPoint]
    var id: Benchmark { benchmark }

    /// The benchmark's total return on the same day (or nil).
    func totalReturn(on date: Date) -> Decimal? {
        points.first { $0.date == date }?.totalReturn
    }
}

extension Benchmark {
    var color: Color {
        switch self {
        case .sp500: .orange
        case .nasdaq100: .purple
        }
    }
}

/// The P&L curve: total return over time, with realized profit as a dashed
/// line, and the same money in index funds if switched on. Hover to see the
/// numbers for any day.
struct TotalReturnChart: View {
    let points: [StockHistoryPoint]
    var benchmarks: [BenchmarkLine] = []
    var height: CGFloat = 260
    var interactive = true

    @State private var selectedDate: Date?

    private var selected: StockHistoryPoint? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Chart {
                ForEach(points) { point in
                    AreaMark(x: .value("Date", point.date), y: .value("Total return", point.totalReturn.doubleValue))
                        .foregroundStyle(.linearGradient(colors: [Color.accentColor.opacity(0.22), Color.accentColor.opacity(0.02)],
                                                         startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Date", point.date), y: .value("Total return", point.totalReturn.doubleValue),
                             series: .value("Line", "Total return"))
                        .foregroundStyle(Color.accentColor)
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Date", point.date), y: .value("Realized", point.realizedPnL.doubleValue),
                             series: .value("Line", "Realized"))
                        .foregroundStyle(Color.green)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
                ForEach(benchmarks) { line in
                    ForEach(line.points) { point in
                        LineMark(x: .value("Date", point.date), y: .value("Total return", point.totalReturn.doubleValue),
                                 series: .value("Line", line.benchmark.title))
                            .foregroundStyle(line.benchmark.color)
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 3]))
                            .interpolationMethod(.monotone)
                    }
                }
                RuleMark(y: .value("Zero", 0))
                    .foregroundStyle(Color.secondary.opacity(0.4))

                if interactive, let selected {
                    RuleMark(x: .value("Selected", selected.date))
                        .foregroundStyle(Color.secondary.opacity(0.6))
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            HistoryTooltip(point: selected, benchmarks: benchmarks)
                        }
                }
            }
            .chartXSelection(value: $selectedDate)
            .chartYAxis { currencyAxis }
            .frame(height: height)

            if interactive {
                HStack(spacing: 16) {
                    LegendItem(color: .accentColor, title: "Total return")
                    LegendItem(color: .green, title: "Realized", dashed: true)
                    ForEach(benchmarks) { line in
                        LegendItem(color: line.benchmark.color, title: "Same money in \(line.benchmark.title)", dashed: true)
                    }
                }
                .font(.caption)
            }
        }
    }
}

/// Market value of your stocks vs the money you've put in.
struct ValueVsInvestedChart: View {
    let points: [StockHistoryPoint]
    @State private var selectedDate: Date?

    private var selected: StockHistoryPoint? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Chart {
                ForEach(points) { point in
                    LineMark(x: .value("Date", point.date), y: .value("Value", point.value.doubleValue),
                             series: .value("Line", "Value"))
                        .foregroundStyle(Color.blue)
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Date", point.date), y: .value("Net invested", point.netInvested.doubleValue),
                             series: .value("Line", "Net invested"))
                        .foregroundStyle(Color.orange)
                        .interpolationMethod(.stepEnd)
                }
                if let selected {
                    RuleMark(x: .value("Selected", selected.date))
                        .foregroundStyle(Color.secondary.opacity(0.6))
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            HistoryTooltip(point: selected)
                        }
                }
            }
            .chartXSelection(value: $selectedDate)
            .chartYAxis { currencyAxis }
            .frame(height: 220)

            HStack(spacing: 16) {
                LegendItem(color: .blue, title: "Market value")
                LegendItem(color: .orange, title: "Net invested")
            }
            .font(.caption)
        }
    }
}

/// Net worth (stocks, bonds, cash, debts) from the daily snapshots.
struct NetWorthChart: View {
    let snapshots: [NetWorthSnapshot]

    var body: some View {
        Chart(snapshots) { snapshot in
            LineMark(x: .value("Date", snapshot.date), y: .value("Net worth", snapshot.netWorth.doubleValue))
                .foregroundStyle(Color.purple)
                .interpolationMethod(.monotone)
            PointMark(x: .value("Date", snapshot.date), y: .value("Net worth", snapshot.netWorth.doubleValue))
                .foregroundStyle(Color.purple)
                .symbolSize(snapshots.count < 30 ? 30 : 0)
        }
        .chartYAxis { currencyAxis }
        .frame(height: 200)
    }
}

/// Dollar labels on the left axis, without cents.
@AxisContentBuilder
private var currencyAxis: some AxisContent {
    AxisMarks(position: .leading) { value in
        AxisGridLine()
        AxisValueLabel {
            if let amount = value.as(Double.self) {
                Text(Decimal(amount).compactCurrency)
            }
        }
    }
}

/// The numbers for the day under the mouse.
private struct HistoryTooltip: View {
    let point: StockHistoryPoint
    var benchmarks: [BenchmarkLine] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(point.date.formatted(date: .abbreviated, time: .omitted)).font(.caption.weight(.semibold))
            row("Total return") { PnLText(amount: point.totalReturn) }
            row("Realized") { PnLText(amount: point.realizedPnL) }
            row("Unrealized") { PnLText(amount: point.unrealizedPnL) }
            row("Value") { Text(point.value.compactCurrency).monospacedDigit() }
            row("Net invested") { Text(point.netInvested.compactCurrency).monospacedDigit() }
            ForEach(benchmarks) { line in
                if let value = line.totalReturn(on: point.date) {
                    row(line.benchmark.title) { PnLText(amount: value) }
                }
            }
        }
        .font(.caption)
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
    }

    private func row<Value: View>(_ title: String, @ViewBuilder value: () -> Value) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            value()
        }
    }
}

private struct LegendItem: View {
    let color: Color
    let title: String
    var dashed = false

    var body: some View {
        HStack(spacing: 6) {
            Capsule()
                .stroke(color, style: StrokeStyle(lineWidth: 2, dash: dashed ? [3, 2] : []))
                .frame(width: 16, height: 2)
            Text(title).foregroundStyle(.secondary)
        }
    }
}
