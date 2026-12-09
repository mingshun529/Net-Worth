import Foundation

/// A number format for text fields that accepts what people actually type:
/// "$1,250.50", "1 250.5" and "1250.5" all become 1250.5.
///
/// Use it as `TextField("Balance", value: $amount, format: .lenientNumber)`.
public struct LenientNumberFormat: ParseableFormatStyle {
    public struct Strategy: ParseStrategy {
        public struct InvalidNumber: Error {}

        public func parse(_ value: String) throws -> Decimal {
            // Keep only digits, the decimal point and a minus sign.
            let cleaned = value.filter { "0123456789.-".contains($0) }
            // What's left must be one plain number, like "-12.5" (not "1.2.3").
            guard cleaned.range(of: #"^-?(\d+\.?\d*|\.\d+)$"#, options: .regularExpression) != nil,
                  let number = Decimal(string: cleaned, locale: Locale(identifier: "en_US"))
            else { throw InvalidNumber() }
            return number
        }
    }

    public init() {}

    public var parseStrategy: Strategy { Strategy() }

    /// Shown in the field without grouping commas, so it's easy to edit.
    public func format(_ value: Decimal) -> String {
        value.formatted(
            .number
                .locale(Locale(identifier: "en_US"))
                .grouping(.never)
                .precision(.fractionLength(0...8))
        )
    }
}

extension FormatStyle where Self == LenientNumberFormat {
    public static var lenientNumber: LenientNumberFormat { LenientNumberFormat() }
}
