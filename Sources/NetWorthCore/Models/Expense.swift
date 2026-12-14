import Foundation

/// The currencies you can log spending in.
public enum SpendingCurrency: String, Codable, CaseIterable, Identifiable, Sendable {
    case sgd
    case myr

    public var id: Self { self }

    /// ISO code, e.g. "SGD", for formatting amounts.
    public var code: String { rawValue.uppercased() }
}

/// One thing you paid for.
public struct Expense: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var date: Date
    /// What you paid, in `currency`. Always positive.
    public var amount: Decimal
    public var currency: SpendingCurrency
    public var categoryID: UUID
    /// Optional text, e.g. "Grab to airport".
    public var note: String
    /// How many ringgit one unit of `currency` was worth on `date`, locked in
    /// so past totals in MYR don't change when the rate moves. Always 1 for
    /// MYR. Nil for SGD until a rate is known.
    public var rateToMYR: Decimal?
    /// True while `rateToMYR` is a stand-in (the latest rate the app had),
    /// to be replaced by that day's closing rate once it's known.
    public var rateIsEstimate: Bool

    public init(
        id: UUID = UUID(),
        date: Date = .now,
        amount: Decimal,
        currency: SpendingCurrency,
        categoryID: UUID = SpendingCategory.othersID,
        note: String = "",
        rateToMYR: Decimal? = nil,
        rateIsEstimate: Bool = false
    ) {
        self.id = id
        self.date = date
        self.amount = amount
        self.currency = currency
        self.categoryID = categoryID
        self.note = note
        self.rateToMYR = currency == .myr ? 1 : rateToMYR
        self.rateIsEstimate = currency == .myr ? false : rateIsEstimate
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            date: try container.decode(Date.self, forKey: .date),
            amount: try container.decode(Decimal.self, forKey: .amount),
            currency: try container.decode(SpendingCurrency.self, forKey: .currency),
            categoryID: try container.decode(UUID.self, forKey: .categoryID),
            note: try container.decode(String.self, forKey: .note),
            rateToMYR: try container.decodeIfPresent(Decimal.self, forKey: .rateToMYR),
            // Added in Step 14; missing means the rate (if any) was final.
            rateIsEstimate: try container.decodeIfPresent(Bool.self, forKey: .rateIsEstimate) ?? false
        )
    }

    /// True when this expense still needs its day's rate looked up.
    public var needsRate: Bool {
        currency != .myr && (rateToMYR == nil || rateIsEstimate)
    }

    /// The amount in ringgit, or nil while an SGD expense has no rate yet.
    public var amountInMYR: Decimal? {
        rateToMYR.map { amount * $0 }
    }

    /// Cleaned up before saving: note trimmed, MYR rate fixed at 1.
    func normalized() -> Expense {
        var copy = self
        copy.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if currency == .myr {
            copy.rateToMYR = 1
            copy.rateIsEstimate = false
        }
        return copy
    }
}
