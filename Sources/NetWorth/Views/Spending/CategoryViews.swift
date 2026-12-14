import SwiftUI
import NetWorthCore

/// "Edit categories": rename, recolour, reorder (drag) and delete.
/// Others always stays last and can't be deleted.
struct CategoriesSheet: View {
    @EnvironmentObject private var store: PortfolioStore
    @Environment(\.dismiss) private var dismiss
    @State private var editing: SpendingCategory?
    @State private var deleting: SpendingCategory?

    private var movable: [SpendingCategory] { store.spending.categories.filter { !$0.isOthers } }

    var body: some View {
        VStack(spacing: 0) {
            Text("Categories")
                .font(.headline)
                .padding(.top, 18)
            Text("Drag to reorder. Others is always last.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.bottom, 8)

            List {
                ForEach(movable) { category in
                    row(category)
                }
                .onMove { from, to in
                    var ids = movable.map(\.id)
                    ids.move(fromOffsets: from, toOffset: to)
                    store.reorderCategories(ids)
                }
                row(store.spending.category(id: SpendingCategory.othersID))
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
            .frame(minHeight: 260)

            HStack {
                Button {
                    editing = SpendingCategory(name: "", color: nextColor)
                } label: {
                    Label("New category", systemImage: "plus")
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 420, height: 460)
        .sheet(item: $editing) { CategoryForm(category: $0) }
        .confirmationDialog(deleteTitle, isPresented: Binding(
            get: { deleting != nil },
            set: { if !$0 { deleting = nil } }
        )) {
            Button("Delete", role: .destructive) {
                if let deleting { store.deleteCategory(id: deleting.id) }
            }
        } message: {
            Text(deleteMessage)
        }
    }

    private func row(_ category: SpendingCategory) -> some View {
        HStack(spacing: 10) {
            CategoryIcon(category: category)
            Text(category.name)
            Spacer()
            let count = expenseCount(category)
            if count > 0 {
                Text("\(count)").foregroundStyle(.secondary).monospacedDigit()
                    .help("\(count) expense\(count == 1 ? "" : "s")")
            }
            Button { editing = category } label: { Image(systemName: "pencil") }
                .buttonStyle(.borderless)
                .help("Edit \(category.name)")
            Button { deleting = category } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .disabled(category.isOthers)
                .help(category.isOthers ? "Others can't be deleted" : "Delete \(category.name)")
        }
        .padding(.vertical, 2)
    }

    private func expenseCount(_ category: SpendingCategory) -> Int {
        store.spending.expenses.filter { $0.categoryID == category.id }.count
    }

    private var deleteTitle: String { "Delete \(deleting?.name ?? "category")?" }

    private var deleteMessage: String {
        guard let deleting else { return "" }
        let count = expenseCount(deleting)
        return count == 0
            ? "It has no expenses."
            : "Its \(count) expense\(count == 1 ? "" : "s") will move to Others."
    }

    private var nextColor: SpendingCategory.Color {
        let used = Set(store.spending.categories.map(\.color))
        return SpendingCategory.Color.allCases.first { !used.contains($0) } ?? .purple
    }
}

/// Add or edit one category: name, icon and colour.
struct CategoryForm: View {
    @EnvironmentObject private var store: PortfolioStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: SpendingCategory
    /// Called after saving, with what was saved.
    let onSaved: (SpendingCategory) -> Void

    init(category: SpendingCategory, onSaved: @escaping (SpendingCategory) -> Void = { _ in }) {
        _draft = State(initialValue: category)
        self.onSaved = onSaved
    }

    private var isNew: Bool { !store.spending.categories.contains { $0.id == draft.id } }

    private var problem: String? {
        let name = draft.name.trimmingCharacters(in: .whitespaces)
        if name.isEmpty { return "Enter a name" }
        let taken = store.spending.categories.contains {
            $0.id != draft.id && $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame
        }
        return taken ? "You already have \(name)" : nil
    }

    var body: some View {
        FormSheet(
            title: isNew ? "New category" : "Edit category",
            isNew: isNew,
            problem: problem,
            onSave: {
                store.saveCategory(draft)
                onSaved(draft)
            },
            onDelete: { store.deleteCategory(id: draft.id) },
            canDelete: !draft.isOthers
        ) {
            TextField("Name", text: $draft.name, prompt: Text("Shopping"))
            Section("Icon") {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 6), count: 12), spacing: 6) {
                    ForEach(iconChoices, id: \.self) { icon in
                        choice(isOn: draft.icon == icon) {
                            Image(systemName: icon).foregroundStyle(draft.tint)
                        } action: { draft.icon = icon }
                        .help(icon)
                    }
                }
            }
            Section("Colour") {
                HStack(spacing: 6) {
                    ForEach(SpendingCategory.Color.allCases, id: \.self) { color in
                        choice(isOn: draft.color == color) {
                            Circle().fill(color.color).frame(width: 16, height: 16)
                        } action: { draft.color = color }
                        .help(color.rawValue.capitalized)
                    }
                }
            }
        }
    }

    /// The choices, plus the current icon if it isn't one of them (Others).
    private var iconChoices: [String] {
        SpendingCategory.iconChoices.contains(draft.icon)
            ? SpendingCategory.iconChoices
            : [draft.icon] + SpendingCategory.iconChoices.dropLast()
    }

    private func choice<Content: View>(
        isOn: Bool,
        @ViewBuilder content: () -> Content,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            content()
                .frame(width: 30, height: 30)
                .background(isOn ? draft.tint.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(isOn ? draft.tint : .clear, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
