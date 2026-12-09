# Net Worth Tracker

A macOS app to track stocks, bonds, cash and debts in one place. Data stays on your Mac.

## Build and run

Needs macOS 14+ and Swift (Xcode or the Command Line Tools: `xcode-select --install`).

```bash
./build-app.sh
open "Net Worth.app"
```

## Where your data is saved

`~/Library/Application Support/NetWorthTracker/portfolio.json` (or **File → Show Data File in Finder**).

It holds your holdings (stocks as a list of trades) plus one snapshot of your totals per day, which the charts will use later. The file stays on your Mac and is never part of this repository. Back it up if you care about your history.

## Stock search and prices

Prices refresh when the app opens (if they're more than 15 minutes old), every 15 minutes while it's open, and with **⌘R** or the refresh button in the toolbar. Each refresh also stores the previous close, which gives **Today's** P&L.

The Add stock form searches Yahoo Finance as you type and fills in the name, ticker, type and latest price. No API key is needed. Only your search text and ticker symbols are sent to Yahoo, never your amounts. These are Yahoo's public web endpoints rather than an official API, so they may change; the source sits behind `MarketDataProvider` and can be swapped in `NetWorthApp.swift`.

When the file format changes, the app upgrades your file on first launch and keeps the old one as `portfolio-v<N>-backup.json` in the same folder.

## Charts

The **Performance** screen shows your total return (P&L curve) and your stocks' market value vs the money you put in, from your first trade to today. These are rebuilt from your trades and Yahoo's past daily prices, adjusted back for stock splits so they match the shares you held each day. The net worth chart (which includes cash, bonds and debts) builds up from the daily snapshots the app saves.

## Dividends

Dividends are added automatically: the app downloads each stock's dividend history (with the price history) and works out what you received from the shares you held before each ex-dividend date. They're counted **after tax**: 30% by default (the US withholding rate without a tax treaty), changeable in **Settings** (⌘,). Dividends appear as "Auto" entries in each stock's trades; ones with an ex-date in the last 30 days show as "Coming soon" until they're likely paid.

## Run the tests

Needs the full Xcode (the Command Line Tools alone can't run Swift tests).

```bash
swift test
```

## Project structure

```
Sources/
├── NetWorthCore/          Data models and calculations. No UI code.
│   ├── Models/            PortfolioItem protocol, StockHolding, BondHolding,
│   │                      CashAccount, Debt, Trade, ItemKind, PortfolioSection,
│   │                      NetWorthSnapshot/History, SavedData (file format)
│   ├── Positions/         Trades → position: PositionCalculator,
│   │                      FIFO and average cost (strategy pattern);
│   │                      StockHistory rebuilds past days for charts;
│   │                      DividendSync adds dividends automatically
│   ├── Migrations/        Reads older save-file formats
│   ├── Portfolio.swift    All items, totals, net worth
│   ├── Portfolio+Stocks.swift    Realized, unrealized, total return
│   ├── Portfolio+Insights.swift  Overview numbers: allocation, top
│   │                      holdings, best/worst stock, interest
│   ├── Services/          Storage behind a protocol (PortfolioRepository),
│   │                      FilePortfolioRepository saves JSON to disk;
│   │                      MarketDataProvider + Yahoo for search and prices;
│   │                      PriceRefresher updates all prices in parallel
│   └── Support/           LenientNumberFormat: accepts "$1,250.50" in fields
└── NetWorth/              The Mac app. Screens only.
    ├── App/               Entry point; connects store, repository and
                           market data provider
    ├── Stores/            PortfolioStore: what the screens read and change
    └── Views/             Sidebar, Overview (one file per panel),
                           Holdings (list + form per type),
                           Stocks (stock page, trade table, trade form),
                           Performance (charts), Settings,
                           Components (shared building blocks, card style)
Tests/NetWorthCoreTests/   Tests for the money math
```

Rules that keep it easy to maintain:

- All money math lives in `NetWorthCore`. Screens never calculate.
- Money uses `Decimal`, not `Double`, so amounts stay exact.
- Storage and price data sit behind protocols, so they can be swapped without touching screens.
- To add a new kind of item: add a case to `ItemKind`, a model conforming to `PortfolioItem`, an array in `Portfolio`, and a list/form view.

## Progress

- [x] Step 1: App window
- [x] Step 2: Add and list holdings (sidebar sections, forms, unrealized P&L)
- [x] Step 3: Save data on this Mac, plus daily snapshots
- [x] Step 4: Overview: net worth cards and stock P&L
- [x] Step 5: Stock search and auto-filled price in the Add form (Yahoo)
- [x] Step 6: Trades engine: buys, sells, dividends; FIFO and average cost; realized P&L and total return
- [x] Step 7: Stock detail page, Add trade form, realized P&L on the Overview
- [x] Step 8: Refresh prices, "last updated", and today's P&L
- [x] Step 9: Charts: P&L curve and stocks value from your first trade, net worth curve
- [x] Step 10: Automatic dividends after withholding tax, Settings window
- [ ] Later: Compare with SPY/QQQ, import trades from a broker CSV, Settings and Keychain, bonds and rates, automatic bank balances
