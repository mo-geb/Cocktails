import SwiftUI

struct NewCocktailSheetView: View {
    let draft: CocktailDraft
    @Environment(\.dismiss) private var dismiss
    @State private var createdCocktail: Cocktail?
    @State private var backgroundColor: Color?

    init(draft: CocktailDraft) {
        self.draft = draft
        self._backgroundColor = State(initialValue: draft.artworkTint)
    }

    var body: some View {
        NavigationStack {
            CocktailEditView(draft: draft, backgroundColor: $backgroundColor) { cocktail in
                createdCocktail = cocktail
            }
            .background { CocktailGradientBackground(backgroundColor: backgroundColor) }
            .navigationDestination(item: $createdCocktail) { cocktail in
                CocktailDetailView(cocktail: cocktail, onDone: { dismiss() })
                    .navigationBarBackButtonHidden(true)
            }
        }
    }
}
