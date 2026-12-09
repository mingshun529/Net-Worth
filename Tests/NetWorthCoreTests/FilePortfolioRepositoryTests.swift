import Foundation
import Testing
@testable import NetWorthCore

/// Checks saving to and loading from a real file (in a temporary folder).
struct FilePortfolioRepositoryTests {
    /// A fresh empty folder for each test.
    private func makeRepository() -> FilePortfolioRepository {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("NetWorthTests-\(UUID().uuidString)", isDirectory: true)
        return FilePortfolioRepository(fileURL: folder.appendingPathComponent("portfolio.json"))
    }

    private func sampleData() -> SavedData {
        let portfolio = Portfolio(
            stocks: [StockHolding(name: "Apple", ticker: "AAPL", shares: Decimal(string: "1.5")!,
                                  averageCost: Decimal(string: "190.37")!, currentPrice: 200)],
            bonds: [BondHolding(name: "Treasury", amount: 5000, couponRate: Decimal(string: "4.25")!,
                                maturityDate: Date(timeIntervalSince1970: 1_900_000_000))],
            cashAccounts: [CashAccount(name: "Savings", balance: Decimal(string: "0.1")!)],
            debts: [Debt(name: "Loan", amountOwed: 300)]
        )
        var history = NetWorthHistory()
        history.record(portfolio, at: Date(timeIntervalSince1970: 1_800_000_000))
        return SavedData(portfolio: portfolio, history: history)
    }

    @Test func missingFileStartsEmpty() throws {
        let loaded = try makeRepository().load()

        #expect(loaded == SavedData())
    }

    @Test func saveThenLoadGivesSameData() throws {
        let repository = makeRepository()
        let original = sampleData()

        try repository.save(original)
        let loaded = try repository.load()

        #expect(loaded == original)
    }

    @Test func amountsStayExact() throws {
        let repository = makeRepository()
        try repository.save(sampleData())
        let loaded = try repository.load()

        #expect(loaded.portfolio.stocks[0].trades[0].price == Decimal(string: "190.37"))
        #expect(loaded.portfolio.cashAccounts[0].balance == Decimal(string: "0.1"))
    }

    @Test func unreadableFileIsKeptAside() throws {
        let repository = makeRepository()
        try repository.save(SavedData())
        try Data("this is not json".utf8).write(to: repository.fileURL)

        #expect(throws: FilePortfolioRepository.LoadError.self) {
            try repository.load()
        }

        // The bad file was moved aside, not deleted.
        let folder = repository.fileURL.deletingLastPathComponent()
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(files.contains { $0.hasPrefix("portfolio-unreadable-") })
        #expect(!FileManager.default.fileExists(atPath: repository.fileURL.path))
    }

    @Test func newerFileVersionIsRefused() throws {
        let repository = makeRepository()
        try repository.save(SavedData())
        let newer = #"{"version": 99, "somethingNew": true}"#
        try Data(newer.utf8).write(to: repository.fileURL)

        #expect(throws: FilePortfolioRepository.LoadError.self) {
            try repository.load()
        }
        // The newer file must be left untouched.
        #expect(try Data(contentsOf: repository.fileURL) == Data(newer.utf8))
    }
}
