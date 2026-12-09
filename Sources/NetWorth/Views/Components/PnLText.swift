import SwiftUI

/// Shows a gain or loss: green when up, red when down, gray when flat.
struct PnLText: View {
    let amount: Decimal
    var percent: Decimal? = nil

    var body: some View {
        Text(label)
            .foregroundStyle(color)
            .monospacedDigit()
    }

    private var label: String {
        guard let percent else { return amount.signedCurrency }
        return "\(amount.signedCurrency) (\(percent.signedPercent))"
    }

    private var color: Color {
        if amount > 0 { return .green }
        if amount < 0 { return .red }
        return .secondary
    }
}
