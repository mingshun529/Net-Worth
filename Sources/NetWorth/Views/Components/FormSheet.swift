import SwiftUI

/// The shared pop-up used to add or edit any item: a form plus
/// Delete / Cancel / Save buttons. Each item type supplies only its fields.
struct FormSheet<Fields: View>: View {
    let title: String
    let isNew: Bool
    let canSave: Bool
    let onSave: () -> Void
    let onDelete: () -> Void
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
                if !isNew {
                    Button("Delete", role: .destructive) { confirmingDelete = true }
                }
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(isNew ? "Add" : "Save") {
                    onSave()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
            }
            .padding()
        }
        .frame(width: 460)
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
