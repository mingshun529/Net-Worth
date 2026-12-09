import SwiftUI
import NetWorthCore

// Look-and-feel for each kind. Kept in the app (not in NetWorthCore)
// because icons and colors are UI decisions.
extension ItemKind {
    var iconName: String {
        switch self {
        case .stock: "chart.line.uptrend.xyaxis"
        case .bond: "doc.text"
        case .cash: "banknote"
        case .debt: "creditcard"
        }
    }

    var tint: Color {
        switch self {
        case .stock: .blue
        case .bond: .purple
        case .cash: .green
        case .debt: .red
        }
    }

    var emptyMessage: String {
        switch self {
        case .stock: "Add the stocks, ETFs and crypto you own to see their value and P&L."
        case .bond: "Add bonds and Treasuries to track their value and interest."
        case .cash: "Add checking and savings accounts to include your cash."
        case .debt: "Add loans, mortgages and credit cards. They're subtracted from your net worth."
        }
    }
}
