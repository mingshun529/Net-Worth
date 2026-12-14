import Foundation

/// Reads a saved file of any known format version and converts it to the
/// current `SavedData`. Each old format keeps its own small set of types,
/// so the current models don't have to remember old shapes.
enum SavedDataMigrator {
    struct VersionHeader: Decodable {
        let version: Int
    }

    /// The format version written in the file (files without one are version 1).
    static func version(of data: Data, decoder: JSONDecoder) -> Int {
        (try? decoder.decode(VersionHeader.self, from: data))?.version ?? 1
    }

    static func decode(_ data: Data, decoder: JSONDecoder) throws -> SavedData {
        switch version(of: data, decoder: decoder) {
        case 1:
            return migrate(try decoder.decode(SavedDataV1.File.self, from: data))
        case 2:
            return migrate(try decoder.decode(SavedDataV2.File.self, from: data))
        default:
            return try decoder.decode(SavedData.self, from: data)
        }
    }

    /// Version 1 → 2: each stock's shares and average cost become one
    /// "starting position" buy, dated at the start of your history.
    static func migrate(_ old: SavedDataV1.File) -> SavedData {
        let openedOn = old.history.first?.date ?? .now
        let stocks = old.portfolio.stocks.map { stock in
            StockHolding(
                id: stock.id,
                name: stock.name,
                ticker: stock.ticker,
                assetType: stock.assetType,
                trades: stock.shares > 0
                    ? [Trade(kind: .buy, date: openedOn, shares: stock.shares, price: stock.averageCost,
                             note: "Starting position (added before trades were tracked)")]
                    : [],
                currentPrice: stock.currentPrice
            )
        }
        let portfolio = Portfolio(
            stocks: stocks,
            bonds: old.portfolio.bonds,
            cashAccounts: old.portfolio.cashAccounts,
            debts: old.portfolio.debts,
            costBasisMethod: .fifo
        )
        // Then on to version 3, which adds spending.
        return migrate(SavedDataV2.File(portfolio: portfolio, history: old.history))
    }

    /// Version 2 → 3: everything stays; spending starts empty with the
    /// default categories.
    static func migrate(_ old: SavedDataV2.File) -> SavedData {
        SavedData(portfolio: old.portfolio, history: old.history, spending: Spending())
    }
}

/// The version 2 file format (Steps 6–12): no spending yet.
enum SavedDataV2 {
    struct File: Decodable {
        let portfolio: Portfolio
        let history: NetWorthHistory
    }
}

/// The version 1 file format (Steps 3–5), kept only for reading old files.
enum SavedDataV1 {
    struct File: Decodable {
        let portfolio: Portfolio
        let history: NetWorthHistory
    }

    struct Portfolio: Decodable {
        let stocks: [Stock]
        let bonds: [BondHolding]
        let cashAccounts: [CashAccount]
        let debts: [Debt]
    }

    struct Stock: Decodable {
        let id: UUID
        let name: String
        let ticker: String
        let assetType: StockHolding.AssetType
        let shares: Decimal
        let averageCost: Decimal
        let currentPrice: Decimal
    }
}
