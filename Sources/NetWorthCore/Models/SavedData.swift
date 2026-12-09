import Foundation

/// Everything the app saves: your portfolio and its daily history.
public struct SavedData: Codable, Equatable {
    /// The current file format. Increase it when the format changes, and add
    /// a conversion for the old format in `SavedDataMigrator`.
    ///
    /// History:
    /// - 1: Steps 3–5. Stocks stored shares and average cost directly.
    /// - 2: Step 6. Stocks store trades; the portfolio stores a cost-basis method.
    public static let currentVersion = 2

    public var version: Int
    public var portfolio: Portfolio
    public var history: NetWorthHistory

    public init(portfolio: Portfolio = Portfolio(), history: NetWorthHistory = NetWorthHistory()) {
        self.version = Self.currentVersion
        self.portfolio = portfolio
        self.history = history
    }
}
