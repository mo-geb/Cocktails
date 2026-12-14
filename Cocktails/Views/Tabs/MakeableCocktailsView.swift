import SwiftUI
import SwiftData

struct MakeableCocktailsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var cocktails: [Cocktail]
    @State private var viewedCocktail: Cocktail?
    @State private var cocktailToDelete: Cocktail?

    private var makeableCocktails: [Cocktail] {
        cocktails
            .filter(\.isMakeable)
            .sorted(using: KeyPathComparator(\.name, comparator: .localizedStandard))
    }

    private var almostMakeableCocktails: [(cocktail: Cocktail, missing: String)] {
        cocktails
            .compactMap { cocktail in
                let missing = cocktail.missingCoreIngredients
                guard missing.count == 1, let missingName = missing.first?.ingredient?.localizedName else { return nil }
                return (cocktail: cocktail, missing: missingName)
            }
            .sorted(using: KeyPathComparator(\.cocktail.name, comparator: .localizedStandard))
    }

    var body: some View {
        // Each list walks every cocktail's ingredients, so build them once per update.
        let makeableCocktails = makeableCocktails
        let almostMakeableCocktails = almostMakeableCocktails

        NavigationStack {
            Group {
                if makeableCocktails.isEmpty && almostMakeableCocktails.isEmpty {
                    ContentUnavailableView(
                        "Nothing to Make",
                        systemImage: "wineglass",
                        description: Text("Stock ingredients in your inventory to see cocktails you can make.")
                    )
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 28) {
                            if !makeableCocktails.isEmpty {
                                section(title: "Ready to make") {
                                    AdaptiveGrid(.cocktails) {
                                        ForEach(makeableCocktails) { cocktail in
                                            CocktailGridCell(cocktail: cocktail, onDelete: { cocktailToDelete = cocktail }) {
                                                viewedCocktail = cocktail
                                            }
                                        }
                                    }
                                }
                            }

                            if !almostMakeableCocktails.isEmpty {
                                section(title: "Almost there") {
                                    AdaptiveGrid(.cocktails) {
                                        ForEach(almostMakeableCocktails, id: \.cocktail.id) { item in
                                            CocktailGridCell(cocktail: item.cocktail, footerLabel: String(localized: "Missing: \(item.missing)"), onDelete: { cocktailToDelete = item.cocktail }) {
                                                viewedCocktail = item.cocktail
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                    .background(Color(.systemGroupedBackground))
                }
            }
            .navigationTitle("Ready to Make")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            .cocktailDeletionDialog($cocktailToDelete)
            .navigationDestination(item: $viewedCocktail) { cocktail in
                CocktailDetailView(cocktail: cocktail)
            }
        }
    }

    @ViewBuilder
    private func section(title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .sectionTitleStyle()
            content()
        }
    }
}

#Preview(traits: .sampleData) {
    MakeableCocktailsView()
}
