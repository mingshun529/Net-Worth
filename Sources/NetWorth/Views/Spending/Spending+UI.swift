import SwiftUI
import NetWorthCore

// Look-and-feel for spending: currency symbols and category colours.
// Kept in the app (not in NetWorthCore) because they're UI decisions.

extension SpendingCurrency {
    /// "S$" or "RM", as people in Singapore and Malaysia write them.
    var symbol: String {
        switch self {
        case .sgd: "S$"
        case .myr: "RM"
        }
    }
}

extension Decimal {
    /// "S$1,234.56" or "RM1,234.56". With `cents: false`, "S$1,235".
    func money(_ currency: SpendingCurrency, cents: Bool = true) -> String {
        let digits = (self < 0 ? -self : self).formatted(
            .number.precision(.fractionLength(cents ? 2 : 0)).locale(Locale(identifier: "en_US"))
        )
        return (self < 0 ? "-" : "") + currency.symbol + digits
    }
}

extension SpendingCategory.Color {
    var color: SwiftUI.Color {
        switch self {
        case .blue: .blue
        case .orange: .orange
        case .green: .green
        case .pink: .pink
        case .purple: .purple
        case .teal: .teal
        case .yellow: .yellow
        case .red: .red
        case .gray: .gray
        }
    }
}

extension SpendingCategory {
    var tint: SwiftUI.Color { color.color }

    /// Icons to choose from when making a category.
    static let iconChoices = [
        "house.fill", "fork.knife", "cup.and.saucer.fill", "cart.fill", "bus.fill", "car.fill",
        "fuelpump.fill", "airplane", "bag.fill", "tshirt.fill", "bolt.fill", "wifi",
        "phone.fill", "cross.case.fill", "heart.fill", "gift.fill", "film.fill", "gamecontroller.fill",
        "book.fill", "graduationcap.fill", "pawprint.fill", "wrench.and.screwdriver.fill", "creditcard.fill", "tag.fill",
    ]
}

/// A category's icon in its colour.
struct CategoryIcon: View {
    let category: SpendingCategory

    var body: some View {
        Image(systemName: category.icon)
            .foregroundStyle(category.tint)
            .frame(width: 18)
    }
}
