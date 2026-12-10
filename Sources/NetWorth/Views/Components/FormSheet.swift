import SwiftUI

/// The shared pop-up used to add or edit any item: a form plus
/// Delete / Cancel / Save buttons. Each item type supplies only its fields.
struct FormSheet<Fields: View>: View {
    let title: String
    let isNew: Bool
    /// What still needs fixing ("Enter a name"). Saving is blocked while set.
    let problem: String?
    let onSave: () -> Void
    let onDelete: () -> Void
    /// False hides the Delete button (e.g. for automatic entries).
    var canDelete = true
    @ViewBuilder let fields: () -> Fields

    @Environment(\.dismiss) private var dismiss
    @State private var confirmingDelete = false

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.headline)
                .padding(.top, 18)

            Form { fields() }
                .formStyle(.grouped)

            HStack {
                if !isNew && canDelete {
                    Button("Delete", role: .destructive) { confirmingDelete = true }
                }
                if let problem {
                    Label(problem, systemImage: "info.circle")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(isNew ? "Add" : "Save") {
                    onSave()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(problem != nil)
            }
            .padding()
        }
        .frame(width: 480)
        .confirmationDialog("Delete this item?", isPresented: $confirmingDelete) {
            Button("Delete", role: .destructive) {
                onDelete()
                dismiss()
            }
        } message: {
            Text("This can't be undone.")
        }
    }
}
