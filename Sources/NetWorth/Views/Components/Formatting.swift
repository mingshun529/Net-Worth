import Foundation

// One place for how money and percentages look, so every screen matches.
//
// Amounts are in US dollars, so they're formatted US-style ("$1,234.56")
// whatever region the Mac is set to (otherwise some regions show "US$").
private let usLocale = Locale(identifier: "en_US")

extension Decimal {
    /// "$1,234.56"
    var currency: String {
        formatted(.currency(code: "USD").locale(usLocale))
    }

    /// "+$1,234.56" or "-$1,234.56" (for gains and losses).
    var signedCurrency: String {
        formatted(.currency(code: "USD").locale(usLocale).sign(strategy: .always(showZero: false)))
    }

    /// "$1,235" (no cents, for sidebars and big numbers).
    var compactCurrency: String {
        formatted(.currency(code: "USD").locale(usLocale).precision(.fractionLength(0)))
    }

    /// 0.256 becomes "+25.6%".
    var signedPercent: String {
        formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
    }

    /// 0.256 becomes "25.6%" (for shares of a total).
    var percent: String {
        formatted(.percent.precision(.fractionLength(0...1)))
    }

    /// For drawing sizes (bar widths), where exactness doesn't matter.
    var doubleValue: Double {
        NSDecimalNumber(decimal: self).doubleValue
    }

    /// A rate stored as a percent number: 4.5 becomes "4.5%".
    var ratePercent: String {
        "\(formatted(.number.precision(.fractionLength(0...2))))%"
    }
}
