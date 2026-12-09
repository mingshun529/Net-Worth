import SwiftUI
import NetWorthCore

/// A search box that suggests stocks, ETFs and crypto as you type.
/// Picking a suggestion calls `onPick`; the form fills itself in from it.
struct StockSearchSection: View {
    let onPick: (SecuritySearchResult) -> Void

    @Environment(\.marketData) private var marketData
    @State private var query = ""
    @State private var results: [SecuritySearchResult] = []
    @State private var status: Status = .idle

    private enum Status: Equatable {
        case idle
        case searching
        case noMatches
        case failed(String)
    }

    /// Wait this long after the last keystroke before searching,
    /// so we don't send a request for every letter.
    private let typingPause: Duration = .milliseconds(300)

    var body: some View {
        Section {
            TextField("Search", text: $query, prompt: Text("Company or ticker, like Apple or VOO"))
            statusRow
            ForEach(results) { result in
                Button { pick(result) } label: { SearchResultRow(result: result) }
                    .buttonStyle(.plain)
            }
        } header: {
            Text("Find a stock, ETF or crypto")
        }
        // Re-runs whenever the text changes, cancelling the previous search.
        .task(id: query) { await search() }
    }

    @ViewBuilder private var statusRow: some View {
        switch status {
        case .idle:
            EmptyView()
        case .searching:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Searching…").foregroundStyle(.secondary)
            }
        case .noMatches:
            Text("No matches. You can still fill in the details below.")
                .foregroundStyle(.secondary)
        case .failed(let message):
            Label(message, systemImage: "wifi.exclamationmark")
                .foregroundStyle(.orange)
        }
    }

    private func search() async {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            results = []
            status = .idle
            return
        }

        do {
            try await Task.sleep(for: typingPause)
        } catch {
            return // The user kept typing; a newer search will run.
        }

        status = .searching
        do {
            let found = try await marketData.search(text)
            results = Array(found.prefix(6))
            status = found.isEmpty ? .noMatches : .idle
        } catch is CancellationError {
            return
        } catch {
            results = []
            status = .failed(error.localizedDescription)
        }
    }

    private func pick(_ result: SecuritySearchResult) {
        onPick(result)
        query = ""
        results = []
        status = .idle
    }
}

/// One suggestion: "Apple Inc." over "AAPL · NASDAQ", with a type badge.
private struct SearchResultRow: View {
    let result: SecuritySearchResult

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(result.name).lineLimit(1)
                Text(result.exchange.isEmpty ? result.symbol : "\(result.symbol) · \(result.exchange)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(result.assetType.title)
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(.quaternary, in: Capsule())
        }
        .contentShape(Rectangle())
    }
}
