import Foundation

/// A group for your spending, like Food or Transport. You can add your own.
public struct SpendingCategory: Identifiable, Codable, Hashable, Sendable {
    /// The colours a category can have. Stored by name so the screens decide
    /// the exact shade (and it can look right in light and dark mode).
    public enum Color: String, Codable, CaseIterable, Sendable {
        case blue, orange, green, pink, purple, teal, yellow, red, gray
    }

    public var id: UUID
    public var name: String
    /// SF Symbol name, e.g. "fork.knife".
    public var icon: String
    public var color: Color

    public init(id: UUID = UUID(), name: String, icon: String = "tag.fill", color: Color = .blue) {
        self.id = id
        self.name = name
        self.icon = icon
        self.color = color
    }

    /// "Others" always exists and can't be deleted: expenses from a
    /// deleted category move there. A fixed id lets every file agree on it.
    public static let othersID = UUID(uuidString: "00000000-0000-0000-0000-0000000000FF")!

    /// What a new install starts with. Others is always last.
    public static let defaults: [SpendingCategory] = [
        SpendingCategory(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
                         name: "Rent", icon: "house.fill", color: .blue),
        SpendingCategory(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
                         name: "Food", icon: "fork.knife", color: .orange),
        SpendingCategory(id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!,
                         name: "Transport", icon: "bus.fill", color: .green),
        others,
    ]

    public static let others = SpendingCategory(id: othersID, name: "Others", icon: "ellipsis.circle.fill", color: .gray)

    public var isOthers: Bool { id == Self.othersID }
}
