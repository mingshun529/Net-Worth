import Foundation

// One place for how money and percentages look, so every screen matches.
extension Decimal {
    /// "$1,234.56"
    var currency: String {
        formatted(.currency(code: "USD"))
    }

    /// "+$1,234.56" or "-$1,234.56" (for gains and losses).
    var signedCurrency: String {
        formatted(.currency(code: "USD").sign(strategy: .always(showZero: false)))
    }

    /// "$1,235" (no cents, for sidebars and big numbers).
    var compactCurrency: String {
        formatted(.currency(code: "USD").precision(.fractionLength(0)))
    }

    /// 0.256 becomes "+25.6%".
    var signedPercent: String {
        formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
    }

    /// A rate stored as a percent number: 4.5 becomes "4.5%".
    var ratePercent: String {
        "\(formatted(.number.precision(.fractionLength(0...2))))%"
    }
}
