import SwiftUI
import NetWorthCore

/// The screens the sidebar can open.
enum SidebarDestination: Hashable {
    case overview
    case list(ItemKind)
}

/// The main window: sidebar on the left, the selected screen on the right.
struct RootView: View {
    @EnvironmentObject private var store: PortfolioStore
    @State private var destination: SidebarDestination? = .overview

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $destination)
        } detail: {
            switch destination ?? .overview {
            case .overview:
                OverviewView(open: { destination = $0 })
            case .list(.stock):
                StockListView()
            case .list(.bond):
                BondListView()
            case .list(.cash):
                CashListView()
            case .list(.debt):
                DebtListView()
            }
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.errorMessage ?? "")
        }
    }
}
