import SwiftUI
import NetWorthCore

// Makes the market data provider available to any screen as
// `@Environment(\.marketData)`. NetWorthApp sets which provider is used.
private struct MarketDataKey: EnvironmentKey {
    static let defaultValue: any MarketDataProvider = YahooMarketDataProvider()
}

extension EnvironmentValues {
    var marketData: any MarketDataProvider {
        get { self[MarketDataKey.self] }
        set { self[MarketDataKey.self] = newValue }
    }
}
