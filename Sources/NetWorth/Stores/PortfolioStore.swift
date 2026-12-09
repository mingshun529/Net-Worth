import Foundation
import NetWorthCore

/// The bridge between the screens and the data.
///
/// Screens read `portfolio` and `history`, and call `save` / `delete`.
/// Every change is saved straight away through the repository, together
/// with today's snapshot, and SwiftUI redraws because both are `@Published`.
@MainActor
final class PortfolioStore: ObservableObject {
    @Published private(set) var portfolio: Portfolio
    @Published private(set) var history: NetWorthHistory
    @Published var errorMessage: String?

    private let repository: PortfolioRepository
    /// Where "now" comes from. Tests can pass a fixed date.
    private let now: () -> Date
    /// True when the saved file must not be overwritten
    /// (it was written by a newer version of the app).
    private var isReadOnly = false

    init(repository: PortfolioRepository, now: @escaping () -> Date = Date.init) {
        self.repository = repository
        self.now = now

        do {
            let saved = try repository.load()
            portfolio = saved.portfolio
            history = saved.history
        } catch {
            portfolio = Portfolio()
            history = NetWorthHistory()
            errorMessage = error.localizedDescription
            if case FilePortfolioRepository.LoadError.newerVersion = error {
                isReadOnly = true
            }
        }

        // Record today's snapshot on launch, so history builds up
        // every day you open the app, even without changes.
        if !portfolio.isEmpty {
            persist()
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

    /// Updates today's snapshot and writes everything to storage.
    private func persist() {
        guard !isReadOnly else { return }
        history.record(portfolio, at: now())
        do {
            try repository.save(SavedData(portfolio: portfolio, history: history))
        } catch {
            errorMessage = "Couldn't save your changes: \(error.localizedDescription)"
        }
    }
}
