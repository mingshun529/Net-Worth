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
    @Published private(set) var isRefreshingPrices = false
    /// Tickers that failed in the last price refresh, with the reason.
    @Published private(set) var priceRefreshFailures: [String: String] = [:]

    /// Your stocks day by day, rebuilt from trades and past prices (for charts).
    @Published private(set) var stockHistory: [StockHistoryPoint] = []
    @Published private(set) var isLoadingHistory = false
    /// Tickers whose past prices couldn't be loaded.
    @Published private(set) var historyFailures: [String: String] = [:]
    /// Dividends you qualified for that haven't been paid yet.
    @Published private(set) var upcomingDividends: [UpcomingDividend] = []

    private let repository: PortfolioRepository
    private let priceRefresher: PriceRefresher
    private let historyLoader: StockHistoryLoader
    /// Past prices and dividends by ticker, kept so the history and
    /// dividends can be redone instantly after every change, without
    /// downloading again.
    private var priceHistories: [String: PriceHistory] = [:]
    /// Where "now" comes from. Tests can pass a fixed date.
    private let now: () -> Date
    /// True when the saved file must not be overwritten
    /// (it was written by a newer version of the app).
    private var isReadOnly = false

    init(
        repository: PortfolioRepository,
        marketData: any MarketDataProvider,
        now: @escaping () -> Date = Date.init
    ) {
        self.repository = repository
        self.priceRefresher = PriceRefresher(provider: marketData)
        self.historyLoader = StockHistoryLoader(provider: marketData)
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

    // MARK: Prices

    /// When prices were last fetched. Nil if never.
    var lastPriceUpdate: Date? { portfolio.lastPriceUpdate }

    /// Fetches the latest price for every stock you hold, then saves.
    func refreshPrices() async {
        guard !isRefreshingPrices, !isReadOnly else { return }
        let tickers = portfolio.tickersToRefresh
        guard !tickers.isEmpty else { return }

        isRefreshingPrices = true
        defer { isRefreshingPrices = false }

        let result = await priceRefresher.refresh(tickers: tickers)
        // Applied to the portfolio as it is now, in case it was edited meanwhile.
        portfolio.apply(result.quotes, fetchedAt: now())
        priceRefreshFailures = result.failures
        if !result.quotes.isEmpty {
            persist()
        }
    }

    /// Refreshes only if some stock's price is older than `maxAge` seconds
    /// or was never fetched.
    func refreshPricesIfStale(maxAge: TimeInterval) async {
        guard portfolio.pricesNeedRefresh(maxAge: maxAge, now: now()) else { return }
        await refreshPrices()
    }

    // MARK: History (charts)

    /// Downloads past prices for every stock you've traded and rebuilds the
    /// day-by-day history. Downloads again only for tickers not loaded yet,
    /// unless `force` is set.
    func loadStockHistory(force: Bool = false) async {
        guard !isLoadingHistory else { return }
        let tickers = Set(portfolio.stocks.filter { !$0.trades.isEmpty }.map(\.normalizedTicker))
        let missing = tickers.subtracting(priceHistories.keys)
        guard force || !missing.isEmpty else {
            rebuildStockHistory()
            return
        }

        isLoadingHistory = true
        defer { isLoadingHistory = false }

        let result = await historyLoader.loadHistories(for: portfolio, today: now())
        priceHistories.merge(result.histories) { _, new in new }
        historyFailures = result.failures
        // Dividends come with the price history: record them, then save.
        persist()
    }

    /// Updates the automatic dividends from the downloaded dividend history.
    private func syncDividends() {
        guard !priceHistories.isEmpty else { return }
        upcomingDividends = portfolio.syncDividends(
            events: priceHistories.mapValues(\.dividends),
            asOf: now()
        )
    }

    /// Recomputes the history from the prices already downloaded. Fast.
    private func rebuildStockHistory() {
        stockHistory = StockHistoryBuilder.build(
            portfolio: portfolio,
            closes: priceHistories.mapValues(\.closes),
            today: now()
        )
    }

    // MARK: Trades

    /// Adds a trade to a stock, or updates it if it already exists.
    func saveTrade(_ trade: Trade, inStock stockID: UUID) {
        portfolio.upsertTrade(trade, inStock: stockID)
        persist()
    }

    func deleteTrades(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        for id in ids {
            portfolio.removeTrade(id: id)
        }
        persist()
    }

    /// Tax withheld on dividends (0.3 = 30%), for every stock.
    func setDividendTaxRate(_ rate: Decimal) {
        guard rate != portfolio.effectiveDividendTaxRate else { return }
        portfolio.dividendTaxRate = rate
        persist()
    }

    /// FIFO or average cost, for every stock.
    func setCostBasisMethod(_ method: CostBasisMethod) {
        guard method != portfolio.costBasisMethod else { return }
        portfolio.costBasisMethod = method
        persist()
    }

    /// Updates today's snapshot and writes everything to storage.
    private func persist() {
        // Dividends depend on your trades, so redo them after every change.
        syncDividends()
        if !stockHistory.isEmpty || !priceHistories.isEmpty {
            rebuildStockHistory()
        }
        guard !isReadOnly else { return }
        history.record(portfolio, at: now())
        do {
            try repository.save(SavedData(portfolio: portfolio, history: history))
        } catch {
            errorMessage = "Couldn't save your changes: \(error.localizedDescription)"
        }
    }
}
