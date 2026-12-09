import Foundation
import NetWorthCore

/// The bridge between the screens and the data.
///
/// Screens read `portfolio` and call `save` / `delete`. The store updates the
/// portfolio, asks the repository to persist it, and SwiftUI redraws
/// automatically because `portfolio` is `@Published`.
@MainActor
final class PortfolioStore: ObservableObject {
    @Published private(set) var portfolio: Portfolio
    @Published var errorMessage: String?

    private let repository: PortfolioRepository

    init(repository: PortfolioRepository) {
        self.repository = repository
        do {
            portfolio = try repository.load()
        } catch {
            portfolio = Portfolio()
            errorMessage = "Couldn't load your data: \(error.localizedDescription)"
        }
    }

    /// Adds a new item or updates an existing one (any type).
    func save<Item: PortfolioItem>(_ item: Item) {
        portfolio.upsert(item.normalized())
        persist()
    }

    func delete(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        portfolio.remove(ids: ids)
        persist()
    }

    func contains(id: UUID) -> Bool {
        portfolio.contains(id: id)
    }

    private func persist() {
        do {
            try repository.save(portfolio)
        } catch {
            errorMessage = "Couldn't save: \(error.localizedDescription)"
        }
    }
}
