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

It holds your holdings (stocks as a list of trades), one snapshot of your totals per day for the charts, and your spending: expenses in SGD and MYR and the categories you sort them into (Rent, Food, Transport, Others, plus any you add). Spending is kept apart from your holdings and doesn't change your net worth. The file stays on your Mac and is never part of this repository. Back it up if you care about your history.

## Stock search and prices

Prices refresh when the app opens (if they're more than 15 minutes old), every 15 minutes while it's open, and with **⌘R** or the refresh button in the toolbar. Each refresh also stores the previous close, which gives **Today's** P&L.

The Add stock form searches Yahoo Finance as you type and fills in the name, ticker, type and latest price. No API key is needed. Only your search text and ticker symbols are sent to Yahoo, never your amounts. These are Yahoo's public web endpoints rather than an official API, so they may change; the source sits behind `MarketDataProvider` and can be swapped in `NetWorthApp.swift`.

When the file format changes, the app upgrades your file on first launch and keeps the old one as `portfolio-v<N>-backup.json` in the same folder.

## Charts

The **Performance** screen shows your total return (P&L curve) and your stocks' market value vs the money you put in, from your first trade to today. These are rebuilt from your trades and Yahoo's past daily prices, adjusted back for stock splits so they match the shares you held each day. The net worth chart (which includes cash, bonds and debts) builds up from the daily snapshots the app saves.

## Dividends

Dividends are added automatically: the app downloads each stock's dividend history (with the price history) and works out what you received from the shares you held before each ex-dividend date. They're counted **after tax**: 30% by default (the US withholding rate without a tax treaty), changeable in **Settings** (⌘,). Dividends appear as "Auto" entries in each stock's trades; ones with an ex-date in the last 30 days show as "Coming soon" until they're likely paid.

## Compare with the S&P 500 and Nasdaq 100

The **Total return over time** chart can show what the same money would have made in an index fund: **SPY** (S&P 500) and **QQQ** (Nasdaq 100). Every buy is replaced by buying the same dollar amount of the fund on the same day, and every sell by selling the same dollar amount; the fund's dividends count after the same tax as yours. Switch each one on or off with the **Compare** checkboxes; the choice is saved. The line above the chart shows how far ahead or behind you are for the chosen range.

## Spending in SGD and MYR

Open **Spending** in the sidebar (under Budget). The **Summary** tab shows the month: what you spent in SGD, in MYR and in total in ringgit (with "on track for" while the month is running), up to 3 insights, each category with its change vs your usual month, and the last 6 months as stacked bars coloured by category (hover for the split, click a bar to open that month). The **SGD · MYR · Total in MYR** switch picks which spending the insights, categories and chart show. While a month is running, a category below usual isn't marked as a drop, since half a month is naturally lower than a whole one.

The **Expenses** tab lists a month's expenses, newest first; use the arrows to change month, search notes and categories, and filter by category or currency. Add one with the **+** button or **⌘N** (File ▸ New Expense; this replaces File ▸ New Window, which the app didn't need). Double-click to edit; right-click or press Delete to remove. In the form, pick a category or make one with **New**. **⋯ ▸ Edit categories** renames, recolours, reorders (drag) and deletes categories; a deleted category's expenses move to Others. The **In MYR** column shows "≈" while a rate is today's estimate and "—" until a rate is known.

Expenses are logged in SGD or MYR. To show everything in ringgit, each SGD expense is converted at the **SGD → MYR rate of the day you spent it** (Yahoo's `SGDMYR=X`, the same free source as stock prices; only the currency pair is sent, never your amounts). Once that day is over, its closing rate is locked in, so your past totals don't change when the rate moves. Weekends and holidays use the last close before them.

An expense from today, or one added while offline, uses the latest rate the app has as an estimate and gets its day's rate on the next refresh. Rates refresh with your stock prices, only if you've logged spending.

Each month's summary works out your total, daily average and what the month is on track for, plus your **usual month**: the average of the last 6 months that have spending. Each category is compared with its usual amount. Up to 3 insights are picked: the category furthest above usual (20% or more), the category that dropped most vs last month (compared up to the same day while the month isn't over, so a half-finished month doesn't look like saving), and your largest expense.

## Bonds

Describe a bond like your broker does: **face value** (what you get back at maturity), **coupon rate**, **maturity date**, and the **price you paid** per 100 of face value (you can type `98 9/32` or `98.28125`).

US Treasuries are valued every day from the **US Treasury daily yield curve** (home.treasury.gov, free, no key): the app reads the market yield for the time left to maturity, works out the bond's price, and adds the interest earned since the last coupon. Checked against a broker: 98.436 vs 98.4375. Rates are published once per business day, so they're refreshed every few hours with your stock prices.

Interest is coupon × face value, paid twice a year. Each bond shows its price vs what you paid, gain, yield to maturity, next coupon and, if you enter the purchase date, the yield you locked in and interest received. Bonds that aren't Treasuries (turn off "US Treasury") use the value you type.

## Try the app with test data

Debug builds can use a different data file, so you can try things without touching your real data:

```bash
NETWORTH_DATA_FILE=/tmp/networth-test.json swift run
```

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
│   │                      NetWorthSnapshot/History, SavedData (file format),
│   │                      Expense, SpendingCategory
│   ├── Positions/         Trades → position: PositionCalculator,
│   │                      FIFO and average cost (strategy pattern);
│   │                      StockHistory rebuilds past days for charts;
│   │                      DividendSync adds dividends automatically;
│   │                      Benchmark replays your trades in SPY / QQQ
│   ├── Bonds/             BondMath (price ↔ yield, accrued interest, coupon
│   │                      dates), YieldCurve + Treasury download (behind
│   │                      the YieldCurveProvider protocol), BondPricer
│   ├── Migrations/        Reads older save-file formats
│   ├── Portfolio.swift    All items, totals, net worth
│   ├── Spending.swift     Expenses and categories, and their rules
│   ├── Spending+Rates.swift     SGD → MYR rate for each expense
│   ├── Spending+Analysis.swift  Monthly totals, usual month, insights,
│   │                      6-month chart bars
│   ├── Portfolio+Stocks.swift    Realized, unrealized, total return
│   ├── Portfolio+Insights.swift  Overview numbers: allocation, top
│   │                      holdings, best/worst stock, interest
│   ├── Services/          Storage behind a protocol (PortfolioRepository),
│   │                      FilePortfolioRepository saves JSON to disk;
│   │                      MarketDataProvider + Yahoo for search and prices;
│   │                      PriceRefresher updates all prices in parallel
│   └── Support/           LenientNumberFormat: accepts "$1,250.50" in fields;
│                          BondPriceFormat: accepts "98 9/32"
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
- [x] Step 11: Bonds with face value and price paid, valued daily from US Treasury rates
- [x] Step 12: Compare your return with the S&P 500 and Nasdaq 100 (same money, same days)
- [ ] Later: Compare with SPY/QQQ, import trades from a broker CSV, Settings and Keychain, bonds and rates, automatic bank balances
