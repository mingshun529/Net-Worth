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
public struct Expense: Identifiable, Codable, Hashable {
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
    /// MYR. Nil for SGD until the rate is known (filled in by Step 14).
    public var rateToMYR: Decimal?

    public init(
        id: UUID = UUID(),
        date: Date = .now,
        amount: Decimal,
        currency: SpendingCurrency,
        categoryID: UUID = SpendingCategory.othersID,
        note: String = "",
        rateToMYR: Decimal? = nil
    ) {
        self.id = id
        self.date = date
        self.amount = amount
        self.currency = currency
        self.categoryID = categoryID
        self.note = note
        self.rateToMYR = currency == .myr ? 1 : rateToMYR
    }

    /// The amount in ringgit, or nil while an SGD expense has no rate yet.
    public var amountInMYR: Decimal? {
        rateToMYR.map { amount * $0 }
    }

    /// Cleaned up before saving: note trimmed, MYR rate fixed at 1.
    func normalized() -> Expense {
        var copy = self
        copy.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if currency == .myr { copy.rateToMYR = 1 }
        return copy
    }
}
