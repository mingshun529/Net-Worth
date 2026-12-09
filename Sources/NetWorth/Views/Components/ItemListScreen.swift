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
    /// Right-click menu (Edit, Delete), double-click to edit, and the
    /// Delete key, for any table of portfolio items.
    func itemTableActions(
        selection: Set<UUID>,
        onEdit: @escaping (UUID) -> Void,
        onDelete: @escaping (Set<UUID>) -> Void
    ) -> some View {
        self
            .contextMenu(forSelectionType: UUID.self) { ids in
                Button("Edit…") { if let id = ids.first { onEdit(id) } }
                    .disabled(ids.count != 1)
                Button("Delete", role: .destructive) { onDelete(ids) }
            } primaryAction: { ids in
                if let id = ids.first { onEdit(id) }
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
