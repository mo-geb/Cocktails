import SwiftUI

struct CocktailSectionCard<Header: View, Content: View>: View {
    @ViewBuilder var header: () -> Header
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header()
            Divider()
            content()
        }
        .padding(20)
        .glassEffect(in: RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous))
        // Keeps swiped rows from sliding out past the card's edge.
        .clipShape(RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous))
    }
}

extension CocktailSectionCard where Header == CocktailSectionTitle {
    init(title: LocalizedStringKey, @ViewBuilder content: @escaping () -> Content) {
        self.header = { CocktailSectionTitle(title: title) }
        self.content = content
    }
}

struct CocktailSectionTitle: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title).sectionTitleStyle()
    }
}
