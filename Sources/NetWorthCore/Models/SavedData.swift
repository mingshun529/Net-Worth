import Foundation

/// Everything the app saves: your portfolio and its daily history.
public struct SavedData: Codable, Equatable {
    /// The current file format. Increase it when the format changes, so
    /// older files can be recognized and converted.
    public static let currentVersion = 1

    public var version: Int
    public var portfolio: Portfolio
    public var history: NetWorthHistory

    public init(portfolio: Portfolio = Portfolio(), history: NetWorthHistory = NetWorthHistory()) {
        self.version = Self.currentVersion
        self.portfolio = portfolio
        self.history = history
    }
}
