import SwiftUI

/// A rounded box with a small title, a big number and an optional detail line.
struct StatCard<Detail: View>: View {
    let title: String
    let value: String
    @ViewBuilder var detail: () -> Detail

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            detail()
                .font(.callout)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .cardStyle()
    }
}

extension StatCard where Detail == EmptyView {
    init(title: String, value: String) {
        self.init(title: title, value: value) { EmptyView() }
    }
}
