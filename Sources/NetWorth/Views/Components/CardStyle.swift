import SwiftUI

/// The rounded box look shared by every card and panel,
/// so changing it here restyles the whole app.
private struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(nsColor: .separatorColor)))
    }
}

extension View {
    func cardStyle() -> some View {
        modifier(CardStyle())
    }
}

/// A titled box for a group of related information, with an optional
/// button or link on the right of the title.
struct Panel<Content: View, Accessory: View>: View {
    let title: String
    @ViewBuilder var accessory: () -> Accessory
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                accessory()
            }
            content()
                .labeledContentStyle(.spread)
        }
        .cardStyle()
    }
}

/// Label on the left, value on the right, for "Label ........ $1,234" rows.
struct SpreadLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline) {
            configuration.label
            Spacer(minLength: 12)
            configuration.content
                .monospacedDigit()
        }
    }
}

extension LabeledContentStyle where Self == SpreadLabeledContentStyle {
    static var spread: SpreadLabeledContentStyle { SpreadLabeledContentStyle() }
}

extension Panel where Accessory == EmptyView {
    init(title: String, @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, accessory: { EmptyView() }, content: content)
    }
}
