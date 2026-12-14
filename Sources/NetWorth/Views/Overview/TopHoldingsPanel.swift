import SwiftUI
import Charts
import NetWorthCore

/// Your holdings: a pie chart of every stock you hold with its share,
/// and your five largest positions with their returns. Click a slice,
/// a name in the list, or a row to open that stock's page.
struct TopHoldingsPanel: View {
    let portfolio: Portfolio
    let onSeeAll: () -> Void
    let onOpenStock: (UUID) -> Void

    private let limit = 5
    /// The slice under the mouse, shared by the pie and the list.
    @State private var hovered: UUID?

    private var slices: [HoldingSlice] { portfolio.holdingSlices }

    var body: some View {
        Panel(title: "Largest holdings") {
            if portfolio.openStocks.count > limit {
                Button("See all \(portfolio.openStocks.count)", action: onSeeAll)
                    .buttonStyle(.link)
            }
        } content: {
            if !slices.isEmpty {
                HStack(alignment: .center, spacing: 28) {
                    HoldingsPie(slices: slices, hovered: $hovered, onOpen: onOpenStock)
                        .frame(width: 240, height: 240)
                    HoldingsLegend(slices: slices, hovered: $hovered, onOpen: onOpenStock)
                        .frame(maxWidth: slices.count > 8 ? 620 : 340)
                    Spacer(minLength: 0)
                }
                Divider()
            }
            returnsTable
        }
    }

    private var returnsTable: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
            GridRow {
                header("Holding")
                header("Value").gridColumnAlignment(.trailing)
                header("Unrealized").gridColumnAlignment(.trailing)
                header("Realized").gridColumnAlignment(.trailing)
                header("Total return").gridColumnAlignment(.trailing)
            }
            Divider()
            ForEach(portfolio.largestStocks(limit: limit)) { stock in
                let position = portfolio.position(of: stock)
                GridRow {
                    Button { onOpenStock(stock.id) } label: {
                        NameCell(name: stock.name, detail: stock.ticker)
                    }
                    .buttonStyle(.plain)
                    .help("Open \(stock.name)")
                    Text(stock.value.currency).monospacedDigit()
                    PnLText(amount: position.unrealizedPnL(at: stock.currentPrice))
                    PnLText(amount: position.realizedPnL)
                    PnLText(amount: position.totalReturn(at: stock.currentPrice),
                            percent: position.totalReturnPercent(at: stock.currentPrice))
                }
            }
        }
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}

/// Colors for the slices, in order (largest first). Repeats after 12.
enum HoldingPalette {
    static let colors: [Color] = [
        .blue, .orange, .green, .purple, .pink, .teal,
        .yellow, .indigo, .red, .mint, .brown, .cyan,
    ]

    static func color(at index: Int) -> Color { colors[index % colors.count] }
}

/// A donut chart: one slice per stock, with its percentage on slices big
/// enough to fit it. The middle shows the stock under the mouse (or the total).
private struct HoldingsPie: View {
    let slices: [HoldingSlice]
    @Binding var hovered: UUID?
    let onOpen: (UUID) -> Void

    private let innerRatio = 0.55

    private var hoveredSlice: HoldingSlice? { slices.first { $0.id == hovered } }

    var body: some View {
        Chart(Array(slices.enumerated()), id: \.element.id) { index, slice in
            SectorMark(
                angle: .value("Value", slice.value.doubleValue),
                innerRadius: .ratio(innerRatio),
                outerRadius: .ratio(hovered == slice.id ? 1 : 0.94),
                angularInset: 1
            )
            .foregroundStyle(HoldingPalette.color(at: index))
            .opacity(hovered == nil || hovered == slice.id ? 1 : 0.45)
            .annotation(position: .overlay) {
                if slice.share >= Decimal(string: "0.05")! {
                    Text(slice.share.wholePercent)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 1)
                }
            }
        }
        .chartLegend(.hidden)
        .chartBackground { proxy in
            GeometryReader { geometry in
                if let frame = proxy.plotFrame {
                    let rect = geometry[frame]
                    centerLabel
                        .frame(width: rect.width * innerRatio * 0.85)
                        .position(x: rect.midX, y: rect.midY)
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            hovered = slice(at: location, in: proxy, geometry: geometry)?.id
                        case .ended:
                            hovered = nil
                        }
                    }
                    .onTapGesture { location in
                        if let slice = slice(at: location, in: proxy, geometry: geometry) {
                            onOpen(slice.stockID)
                        }
                    }
            }
        }
        .animation(.easeOut(duration: 0.15), value: hovered)
    }

    @ViewBuilder private var centerLabel: some View {
        VStack(spacing: 2) {
            if let slice = hoveredSlice {
                Text(slice.label).font(.headline).lineLimit(1)
                Text(slice.share.wholePercent).font(.title3.weight(.semibold)).monospacedDigit()
                Text(slice.value.compactCurrency).font(.caption).foregroundStyle(.secondary)
                Text("Click to open").font(.caption2).foregroundStyle(.tertiary)
            } else {
                Text("Stocks").font(.caption).foregroundStyle(.secondary)
                Text(slices.sum(\.value).compactCurrency).font(.title3.weight(.semibold)).monospacedDigit()
                Text("\(slices.count) holdings").font(.caption).foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.7)
    }

    /// Which slice is at a point: its angle from 12 o'clock, clockwise,
    /// as a share of the full circle. Nil in the hole or outside the pie.
    private func slice(at location: CGPoint, in proxy: ChartProxy, geometry: GeometryProxy) -> HoldingSlice? {
        guard let frame = proxy.plotFrame else { return nil }
        let rect = geometry[frame]
        let dx = location.x - rect.midX, dy = location.y - rect.midY
        let radius = min(rect.width, rect.height) / 2
        let distance = (dx * dx + dy * dy).squareRoot()
        guard distance >= radius * innerRatio, distance <= radius else { return nil }

        var angle = atan2(dx, -dy)
        if angle < 0 { angle += 2 * .pi }
        let target = Decimal(angle / (2 * .pi))
        var start = Decimal.zero
        for slice in slices {
            start += slice.share
            if target < start { return slice }
        }
        return slices.last
    }
}

/// Every holding with its color, share and value. Click to open.
private struct HoldingsLegend: View {
    let slices: [HoldingSlice]
    @Binding var hovered: UUID?
    let onOpen: (UUID) -> Void

    var body: some View {
        // Two columns when there are many holdings.
        let columns = slices.count > 8 ? 2 : 1
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 24, alignment: .leading), count: columns),
                  alignment: .leading, spacing: 4) {
            ForEach(Array(slices.enumerated()), id: \.element.id) { index, slice in
                Button { onOpen(slice.stockID) } label: {
                    HStack(spacing: 8) {
                        Circle().fill(HoldingPalette.color(at: index)).frame(width: 9, height: 9)
                        Text(slice.label).fontWeight(.medium).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(slice.share.wholePercent).monospacedDigit()
                        Text(slice.value.compactCurrency)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .frame(minWidth: 56, alignment: .trailing)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(hovered == slice.id ? Color.secondary.opacity(0.15) : .clear,
                                in: RoundedRectangle(cornerRadius: 5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { inside in
                    if inside { hovered = slice.id } else if hovered == slice.id { hovered = nil }
                }
                .help("Open \(slice.name)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Decimal {
    /// A share as a percent with one decimal: 0.2437 → "24.4%".
    var wholePercent: String {
        formatted(.percent.precision(.fractionLength(1)).locale(Locale(identifier: "en_US")))
    }
}

extension Sequence {
    fileprivate func sum(_ amount: (Element) -> Decimal) -> Decimal {
        reduce(Decimal.zero) { $0 + amount($1) }
    }
}
