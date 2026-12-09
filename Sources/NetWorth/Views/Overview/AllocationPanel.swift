import SwiftUI
import NetWorthCore

/// "Where your money is": a colored bar split by kind, with a legend.
struct AllocationPanel: View {
    let slices: [AllocationSlice]

    private let gap: CGFloat = 2

    var body: some View {
        Panel(title: "Where your money is") {
            if slices.isEmpty {
                Text("Add assets to see how your money is split.")
                    .foregroundStyle(.secondary)
            } else {
                bar
                legend
            }
        }
    }

    private var bar: some View {
        GeometryReader { geometry in
            let usable = geometry.size.width - gap * CGFloat(max(slices.count - 1, 0))
            HStack(spacing: gap) {
                ForEach(slices) { slice in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(slice.kind.tint)
                        .frame(width: max(3, usable * slice.share.doubleValue))
                }
            }
        }
        .frame(height: 14)
    }

    private var legend: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
            ForEach(slices) { slice in
                GridRow {
                    HStack(spacing: 8) {
                        Circle().fill(slice.kind.tint).frame(width: 9, height: 9)
                        Text(slice.kind.title)
                    }
                    Text(slice.share.percent)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .gridColumnAlignment(.trailing)
                    Text(slice.amount.currency)
                        .monospacedDigit()
                        .gridColumnAlignment(.trailing)
                }
            }
        }
    }
}
