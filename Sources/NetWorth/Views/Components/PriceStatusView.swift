import SwiftUI
import NetWorthCore

/// Toolbar item: "Prices updated 5 min ago", a refresh button, and a
/// warning icon if some tickers couldn't be updated.
struct PriceStatusView: View {
    @EnvironmentObject private var store: PortfolioStore

    var body: some View {
        HStack(spacing: 8) {
            if !store.priceRefreshFailures.isEmpty || store.bondPriceFailure != nil {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .help(failureHelp)
            }

            // Redraws every 30 seconds so "5 min ago" stays accurate.
            TimelineView(.periodic(from: .now, by: 30)) { context in
                Text(statusText(now: context.date))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Button {
                Task { await store.refreshPrices() }
            } label: {
                if store.isRefreshingPrices {
                    ProgressView().controlSize(.small)
                } else {
                    Label("Refresh prices", systemImage: "arrow.clockwise")
                }
            }
            .disabled(store.isRefreshingPrices)
            .help("Get the latest prices (⌘R)")
        }
    }

    private func statusText(now: Date) -> String {
        if store.isRefreshingPrices { return "Updating prices…" }
        guard let last = store.lastPriceUpdate else { return "Prices not updated yet" }
        if now.timeIntervalSince(last) < 60 { return "Prices updated just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return "Prices updated \(formatter.localizedString(for: last, relativeTo: now))"
    }

    private var failureHelp: String {
        let lines = store.priceRefreshFailures
            .sorted { $0.key < $1.key }
            .map { "\($0.key): \($0.value)" }
            + (store.bondPriceFailure.map { ["Treasury rates (bonds): \($0)"] } ?? [])
        return "Couldn't update:\n" + lines.joined(separator: "\n")
    }
}

/// "+$12.34 (+1.2%) today", or nothing when there's no previous close yet.
struct TodayChangeText: View {
    let amount: Decimal?
    let percent: Decimal?

    var body: some View {
        if let amount {
            HStack(spacing: 4) {
                PnLText(amount: amount, percent: percent)
                Text("today").foregroundStyle(.secondary)
            }
        }
    }
}
