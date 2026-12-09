import Foundation

/// A bond price field that also accepts the 32nds brokers show for
/// Treasuries: "98 9/32" and "98-09" both mean 98.28125. Plain numbers
/// like "98.28125" work too.
public struct BondPriceFormat: ParseableFormatStyle {
    public struct Strategy: ParseStrategy {
        public func parse(_ value: String) throws -> Decimal {
            let text = value.trimmingCharacters(in: .whitespaces)
            // "98 9/32" or "98 9/32nds"
            if let match = text.wholeMatch(of: #/(\d+)\s+(\d+)\/32(nds)?/#),
               let whole = Decimal(string: String(match.1)), let n = Decimal(string: String(match.2)) {
                return whole + n / 32
            }
            // "98-09" (Treasury quote style)
            if let match = text.wholeMatch(of: #/(\d+)-(\d{1,2})/#),
               let whole = Decimal(string: String(match.1)), let n = Decimal(string: String(match.2)) {
                return whole + n / 32
            }
            return try LenientNumberFormat.Strategy().parse(text)
        }
    }

    public init() {}

    public var parseStrategy: Strategy { Strategy() }

    public func format(_ value: Decimal) -> String {
        LenientNumberFormat().format(value)
    }
}

extension FormatStyle where Self == BondPriceFormat {
    public static var bondPrice: BondPriceFormat { BondPriceFormat() }
}
