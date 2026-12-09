import SwiftUI
import NetWorthCore

/// The shared frame around every list screen: title, total, "Add" button,
/// and a friendly message when the list is empty. Each list screen only
/// supplies its own table.
struct ItemListScreen<Content: View>: View {
    @EnvironmentObject private var store: PortfolioStore
    let kind: ItemKind
    let onAdd: () -> Void
    @ViewBuilder let content: () -> Content

    private var isEmpty: Bool { store.portfolio.items(of: kind).isEmpty }

    var body: some View {
        Group {
            if isEmpty {
                ContentUnavailableView {
                    Label("Add your first \(kind.singularTitle.lowercased())", systemImage: kind.iconName)
                } description: {
                    Text(kind.emptyMessage)
                } actions: {
                    Button("Add \(kind.singularTitle.lowercased())", action: onAdd)
                        .buttonStyle(.borderedProminent)
                }
            } else {
                content()
            }
        }
        .navigationTitle(kind.title)
        .navigationSubtitle(subtitle)
        .toolbar {
            Button(action: onAdd) {
                Label("Add \(kind.singularTitle.lowercased())", systemImage: "plus")
            }
            .help("Add \(kind.singularTitle.lowercased())")
        }
    }

    private var subtitle: String {
        let count = store.portfolio.items(of: kind).count
        guard count > 0 else { return "" }
        return "\(count) item\(count == 1 ? "" : "s") · \(store.portfolio.total(of: kind).currency)"
    }
}

extension View {
    /// Right-click menu (Open, Edit, Delete), double-click, and the Delete
    /// key, for any table of rows identified by UUID.
    ///
    /// With `onOpen`, double-click opens the row (e.g. a stock's page);
    /// without it, double-click edits.
    func itemTableActions(
        selection: Set<UUID>,
        onOpen: ((UUID) -> Void)? = nil,
        editTitle: String = "Edit…",
        onEdit: @escaping (UUID) -> Void,
        onDelete: @escaping (Set<UUID>) -> Void
    ) -> some View {
        self
            .contextMenu(forSelectionType: UUID.self) { ids in
                if let onOpen {
                    Button("Open") { if let id = ids.first { onOpen(id) } }
                        .disabled(ids.count != 1)
                }
                Button(editTitle) { if let id = ids.first { onEdit(id) } }
                    .disabled(ids.count != 1)
                Button("Delete", role: .destructive) { onDelete(ids) }
            } primaryAction: { ids in
                guard let id = ids.first else { return }
                (onOpen ?? onEdit)(id)
            }
            .onDeleteCommand { onDelete(selection) }
    }
}

/// Name on top, a smaller detail line underneath (e.g. the ticker).
struct NameCell: View {
    let name: String
    var detail: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(name)
            if !detail.isEmpty {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
