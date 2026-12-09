import Foundation

/// Somewhere a portfolio can be loaded from and saved to.
///
/// The app only talks to this protocol, so the storage can be swapped
/// without changing any screen. Step 2 uses `InMemoryPortfolioRepository`;
/// Step 3 adds one that saves to a file on your Mac.
public protocol PortfolioRepository: AnyObject {
    func load() throws -> Portfolio
    func save(_ portfolio: Portfolio) throws
}

/// Keeps the portfolio in memory only. Everything is lost when the app quits.
/// Useful for now, and for tests and previews later.
public final class InMemoryPortfolioRepository: PortfolioRepository {
    private var stored: Portfolio

    public init(_ initial: Portfolio = Portfolio()) {
        stored = initial
    }

    public func load() throws -> Portfolio { stored }

    public func save(_ portfolio: Portfolio) throws { stored = portfolio }
}
