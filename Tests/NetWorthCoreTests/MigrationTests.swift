import Foundation
import Testing
@testable import NetWorthCore

/// Checks that files saved by older versions of the app still open.
struct MigrationTests {
    /// A real-shaped version 1 file (Steps 3–5).
    private let version1File = """
    {
      "version": 1,
      "history": { "snapshots": [
        { "date": "2026-12-01T00:00:00Z", "stockCostBasis": 1291.58, "stockValue": 1123.83, "totalAssets": 1123.83, "totalDebts": 0 }
      ] },
      "portfolio": {
        "stocks": [ { "id": "11111111-1111-1111-1111-111111111111", "name": "NVIDIA Corporation", "ticker": "NVDA",
                      "assetType": "stock", "shares": 20.89397, "averageCost": 145.8713, "currentPrice": 129.86 } ],
        "bonds": [],
        "cashAccounts": [ { "id": "22222222-2222-2222-2222-222222222222", "name": "Savings",
                            "accountType": "savings", "balance": 1000, "interestRate": 4 } ],
        "debts": []
      }
    }
    """

    private var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    @Test func version1StocksBecomeAStartingBuy() throws {
        let saved = try SavedDataMigrator.decode(Data(version1File.utf8), decoder: decoder)
        let nvda = try #require(saved.portfolio.stocks.first)
        let trade = try #require(nvda.trades.first)

        #expect(saved.version == SavedData.currentVersion)
        #expect(nvda.id == UUID(uuidString: "11111111-1111-1111-1111-111111111111"))
        #expect(nvda.trades.count == 1)
        #expect(trade.kind == .buy)
        #expect(trade.shares == Decimal(string: "20.89397"))
        #expect(trade.price == Decimal(string: "145.8713"))
        #expect(trade.date == ISO8601DateFormatter().date(from: "2026-12-01T00:00:00Z"))
        #expect(nvda.shares == Decimal(string: "20.89397"))
        #expect(saved.portfolio.costBasisMethod == .fifo)
    }

    @Test func version1KeepsEverythingElse() throws {
        let saved = try SavedDataMigrator.decode(Data(version1File.utf8), decoder: decoder)

        #expect(saved.portfolio.cashAccounts.map(\.name) == ["Savings"])
        #expect(saved.history.snapshots.count == 1)
        #expect(saved.history.first?.stockRealizedPnL == nil) // old snapshots didn't have it
    }

    /// A version 2 file (Steps 6–12), before spending existed.
    private let version2File = """
    {
      "version": 2,
      "history": { "snapshots": [] },
      "portfolio": {
        "stocks": [], "bonds": [], "debts": [], "costBasisMethod": "fifo",
        "cashAccounts": [ { "id": "22222222-2222-2222-2222-222222222222", "name": "Savings",
                            "accountType": "savings", "balance": 1000, "interestRate": 4 } ]
      }
    }
    """

    @Test func version1AlsoGetsSpending() throws {
        let saved = try SavedDataMigrator.decode(Data(version1File.utf8), decoder: decoder)

        #expect(saved.spending == Spending())
    }

    @Test func version2KeepsPortfolioAndStartsSpendingEmpty() throws {
        let saved = try SavedDataMigrator.decode(Data(version2File.utf8), decoder: decoder)

        #expect(saved.version == SavedData.currentVersion)
        #expect(saved.portfolio.cashAccounts.map(\.name) == ["Savings"])
        #expect(saved.spending.isEmpty)
        #expect(saved.spending.categories.map(\.name) == ["Rent", "Food", "Transport", "Others"])
    }

    @Test func repositoryUpgradesVersion2AndKeepsACopy() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("NetWorthMigration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let fileURL = folder.appendingPathComponent("portfolio.json")
        try Data(version2File.utf8).write(to: fileURL)

        let repository = FilePortfolioRepository(fileURL: fileURL)
        var loaded = try repository.load()
        loaded.spending.save(Expense(amount: 9, currency: .myr))
        try repository.save(loaded)

        let copy = folder.appendingPathComponent("portfolio-v2-backup.json")
        #expect(try Data(contentsOf: copy) == Data(version2File.utf8))
        #expect(try repository.load() == loaded)
    }

    @Test func repositoryUpgradesFileAndKeepsACopy() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("NetWorthMigration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let fileURL = folder.appendingPathComponent("portfolio.json")
        try Data(version1File.utf8).write(to: fileURL)

        let repository = FilePortfolioRepository(fileURL: fileURL)
        let loaded = try repository.load()
        try repository.save(loaded)

        // A copy of the old file is kept, untouched.
        let copy = folder.appendingPathComponent("portfolio-v1-backup.json")
        #expect(try Data(contentsOf: copy) == Data(version1File.utf8))
        // The file is now in the current format and loads the same.
        #expect(try repository.load() == loaded)
        #expect(SavedDataMigrator.version(of: try Data(contentsOf: fileURL), decoder: decoder) == SavedData.currentVersion)
    }
}
