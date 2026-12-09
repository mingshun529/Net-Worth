import Foundation

/// Somewhere the app's data can be loaded from and saved to.
///
/// The app only talks to this protocol, so the storage can be swapped
/// without changing any screen.
public protocol PortfolioRepository: AnyObject {
    func load() throws -> SavedData
    func save(_ data: SavedData) throws
}

/// Keeps data in memory only. Everything is lost when the app quits.
/// Used by tests and previews.
public final class InMemoryPortfolioRepository: PortfolioRepository {
    private var stored: SavedData

    public init(_ initial: SavedData = SavedData()) {
        stored = initial
    }

    public func load() throws -> SavedData { stored }

    public func save(_ data: SavedData) throws { stored = data }
}
