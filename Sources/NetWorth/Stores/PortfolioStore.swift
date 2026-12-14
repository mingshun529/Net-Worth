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
    /// Your expenses and spending categories (kept apart from net worth).
    @Published private(set) var spending: Spending
    /// Why the last SGD → MYR rate download failed, or nil.
    @Published private(set) var exchangeRateFailure: String?
    @Published var errorMessage: String?
    @Published private(set) var isRefreshingPrices = false
    /// Tickers that failed in the last price refresh, with the reason.
    @Published private(set) var priceRefreshFailures: [String: String] = [:]

    /// Your stocks day by day, rebuilt from trades and past prices (for charts).
    @Published private(set) var stockHistory: [StockHistoryPoint] = []
    @Published private(set) var isLoadingHistory = false
    /// Tickers whose past prices couldn't be loaded.
    @Published private(set) var historyFailures: [String: String] = [:]
    /// The same money in each benchmark, day by day (matches `stockHistory`).
    @Published private(set) var benchmarkHistory: [Benchmark: [BenchmarkPoint]] = [:]
    /// Dividends you qualified for that haven't been paid yet.
    @Published private(set) var upcomingDividends: [UpcomingDividend] = []
    /// The latest US Treasury yields, used to value Treasuries.
    @Published private(set) var yieldCurve: YieldCurve?
    /// Why the Treasury rates couldn't be loaded last time, if they couldn't.
    @Published private(set) var bondPriceFailure: String?
    /// When the Treasury rates were last downloaded.
    private var yieldCurveFetchedAt: Date?

    private let repository: PortfolioRepository
    private let priceRefresher: PriceRefresher
    private let historyLoader: StockHistoryLoader
    private let yieldCurveProvider: any YieldCurveProvider
    private let exchangeRateLoader: ExchangeRateLoader
    private var isLoadingRates = false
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
        yieldCurveProvider: any YieldCurveProvider = TreasuryYieldCurveProvider(),
        now: @escaping () -> Date = Date.init
    ) {
        self.repository = repository
        self.priceRefresher = PriceRefresher(provider: marketData)
        self.historyLoader = StockHistoryLoader(provider: marketData)
        self.exchangeRateLoader = ExchangeRateLoader(provider: marketData)
        self.yieldCurveProvider = yieldCurveProvider
        self.now = now

        do {
            let saved = try repository.load()
            portfolio = saved.portfolio
            history = saved.history
            spending = saved.spending
        } catch {
            portfolio = Portfolio()
            history = NetWorthHistory()
            spending = Spending()
            errorMessage = error.localizedDescription
            if case FilePortfolioRepository.LoadError.newerVersion = error {
                isReadOnly = true
            }
        }

        // Record today's snapshot on launch, so history builds up
        // every day you open the app, even without changes.
        if !portfolio.isEmpty || !spending.isEmpty {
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

    /// Fetches the latest price for every stock you hold and the latest
    /// Treasury rates for your bonds, then saves.
    func refreshPrices() async {
        guard !isRefreshingPrices, !isReadOnly else { return }
        let tickers = portfolio.tickersToRefresh
        let hasTreasuries = !portfolio.treasuryBonds.isEmpty
        guard !tickers.isEmpty || hasTreasuries else { return }

        isRefreshingPrices = true
        defer { isRefreshingPrices = false }

        // Stocks and Treasury rates download at the same time.
        async let stockResult = priceRefresher.refresh(tickers: tickers)
        async let curveResult = hasTreasuries ? loadYieldCurve() : nil
        let (result, curve) = await (stockResult, curveResult)

        // Applied to the portfolio as it is now, in case it was edited meanwhile.
        portfolio.apply(result.quotes, fetchedAt: now())
        priceRefreshFailures = result.failures
        if let curve {
            yieldCurve = curve
            yieldCurveFetchedAt = now()
        }
        if !result.quotes.isEmpty || curve != nil {
            persist()
        }
    }

    /// The latest Treasury yields, or nil (with `bondPriceFailure` set).
    private func loadYieldCurve() async -> YieldCurve? {
        do {
            let curve = try await yieldCurveProvider.latestCurve(asOf: now())
            bondPriceFailure = nil
            return curve
        } catch {
            bondPriceFailure = error.localizedDescription
            return nil
        }
    }

    /// Refreshes only if some stock's price is older than `maxAge` seconds,
    /// a Treasury hasn't been priced in 4 hours (rates change once a day),
    /// or something was never priced.
    func refreshPricesIfStale(maxAge: TimeInterval) async {
        let stocksStale = portfolio.pricesNeedRefresh(maxAge: maxAge, now: now())
        let bondsStale = !portfolio.treasuryBonds.isEmpty
            && (yieldCurveFetchedAt.map { now().timeIntervalSince($0) >= 4 * 3600 } ?? true)
        guard stocksStale || bondsStale else { return }
        await refreshPrices()
    }

    // MARK: History (charts)

    /// Downloads past prices for every stock you've traded and rebuilds the
    /// day-by-day history. Downloads again only for tickers not loaded yet,
    /// unless `force` is set.
    func loadStockHistory(force: Bool = false) async {
        guard !isLoadingHistory else { return }
        let benchmarkTickers = Set(Benchmark.allCases.map(\.ticker))
        let tickers = Set(portfolio.stocks.filter { !$0.trades.isEmpty }.map(\.normalizedTicker))
            .union(benchmarkTickers)
        let missing = tickers.subtracting(priceHistories.keys)
        guard force || !missing.isEmpty else {
            rebuildStockHistory()
            return
        }

        isLoadingHistory = true
        defer { isLoadingHistory = false }

        let result = await historyLoader.loadHistories(for: portfolio, extraTickers: benchmarkTickers, today: now())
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
        let days = stockHistory.map(\.date)
        benchmarkHistory = Dictionary(uniqueKeysWithValues: Benchmark.allCases.compactMap { benchmark in
            guard let history = priceHistories[benchmark.ticker] else { return nil }
            return (benchmark, BenchmarkSimulator.simulate(
                trades: portfolio.stockCashFlowTrades, history: history,
                taxRate: portfolio.effectiveDividendTaxRate, days: days
            ))
        })
    }

    /// Shows or hides a benchmark on the charts. Remembered in your data file.
    func setBenchmark(_ benchmark: Benchmark, shown: Bool) {
        var shownList = portfolio.effectiveBenchmarks.filter { $0 != benchmark }
        if shown { shownList.append(benchmark) }
        portfolio.comparedBenchmarks = Benchmark.allCases.filter(shownList.contains)
        persist()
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

    // MARK: Spending

    /// Adds a new expense or updates an existing one. An SGD expense gets
    /// the last known rate straight away, then its day's rate once online.
    func saveExpense(_ expense: Expense) {
        spending.save(expense)
        spending.applyRates(closes: [], today: now())
        saveSpending()
        if spending.needsRates {
            Task { await refreshExchangeRates() }
        }
    }

    func deleteExpenses(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        spending.deleteExpenses(ids: ids)
        saveSpending()
    }

    /// Adds a new category or updates an existing one.
    func saveCategory(_ category: SpendingCategory) {
        spending.save(category)
        saveSpending()
    }

    /// Deletes a category; its expenses move to Others.
    func deleteCategory(id: UUID) {
        spending.deleteCategory(id: id)
        saveSpending()
    }

    /// Downloads SGD → MYR rates if an expense still needs its day's rate
    /// or the latest rate is older than `maxAge` seconds.
    func refreshExchangeRatesIfNeeded(maxAge: TimeInterval) async {
        guard !spending.isEmpty else { return }
        let rateIsOld = spending.latestRate.map { now().timeIntervalSince($0.date) >= maxAge } ?? true
        guard spending.needsRates || rateIsOld else { return }
        await refreshExchangeRates()
    }

    /// Gets the latest rate (and past daily rates if any expense needs
    /// them), gives each SGD expense its rate, then saves.
    func refreshExchangeRates() async {
        guard !isLoadingRates, !isReadOnly else { return }
        isLoadingRates = true
        defer { isLoadingRates = false }

        let result = await exchangeRateLoader.load(historyFrom: spending.oldestDateNeedingRate, today: now())
        exchangeRateFailure = result.failure
        // Applied to spending as it is now, in case it was edited meanwhile.
        if let latest = result.latest {
            spending.setLatestRate(latest)
        }
        spending.applyRates(closes: result.closes, today: now())
        if result.latest != nil || !result.closes.isEmpty {
            saveSpending()
        }
    }

    func reorderCategories(_ ids: [UUID]) {
        spending.reorderCategories(ids)
        saveSpending()
    }

    /// Writes everything without redoing dividends, bonds and charts,
    /// since spending doesn't affect them.
    private func saveSpending() {
        guard !isReadOnly else { return }
        do {
            try repository.save(SavedData(portfolio: portfolio, history: history, spending: spending))
        } catch {
            errorMessage = "Couldn't save your changes: \(error.localizedDescription)"
        }
    }

    /// Updates today's snapshot and writes everything to storage.
    private func persist() {
        // Dividends depend on your trades, so redo them after every change.
        syncDividends()
        // Value Treasuries (including one just added or edited) from today's rates.
        if let yieldCurve {
            portfolio.applyYieldCurve(yieldCurve, on: now())
        }
        if !stockHistory.isEmpty || !priceHistories.isEmpty {
            rebuildStockHistory()
        }
        guard !isReadOnly else { return }
        history.record(portfolio, at: now())
        do {
            try repository.save(SavedData(portfolio: portfolio, history: history, spending: spending))
        } catch {
            errorMessage = "Couldn't save your changes: \(error.localizedDescription)"
        }
    }
}
