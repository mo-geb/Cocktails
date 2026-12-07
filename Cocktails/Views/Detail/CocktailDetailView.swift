import SwiftUI
import SwiftData
import StoreKit

struct CocktailDetailView: View {
    @Environment(\.requestReview) private var requestReview

    private let cocktail: Cocktail
    private let onDone: (() -> Void)?
    @State private var backgroundColor: Color?
    @State private var isEditing = false

    init(cocktail: Cocktail, onDone: (() -> Void)? = nil) {
        self.cocktail = cocktail
        self.onDone = onDone
    }

    var body: some View {
        Group {
            if isEditing {
                CocktailEditView(cocktail: cocktail, backgroundColor: $backgroundColor, onFinish: finishEditing)
                    .transition(.opacity)
            } else {
                detailView
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isEditing)
        .background { CocktailGradientBackground(backgroundColor: backgroundColor) }
        // Computed here rather than in `init`, which runs on every parent update
        // and would sample the artwork each time only for @State to discard it.
        .onAppear {
            if backgroundColor == nil { backgroundColor = cocktail.artworkTint }
        }
        // On the container rather than `detailView`, which is recreated each time
        // editing ends — that would count one visit as several views.
        .task {
            if ReviewManager.recordCocktailViewed() {
                try? await Task.sleep(for: .seconds(1))
                requestReview()
            }
        }
    }

    private func finishEditing() {
        backgroundColor = cocktail.artworkTint
        isEditing = false
    }

    // Each section is its own view so a change one section reads (say, the
    // favourite flag in the toolbar) doesn't re-run the others.
    private var detailView: some View {
        ScrollView {
            GlassEffectContainer(spacing: 18) {
                VStack(spacing: 18) {
                    CocktailDetailArtwork(cocktail: cocktail)
                    CocktailDetailTitle(cocktail: cocktail)
                    CocktailPropertiesPill(cocktail: cocktail)
                    CocktailIngredientsCard(cocktail: cocktail, role: .core)
                    CocktailIngredientsCard(cocktail: cocktail, role: .garnish)
                    CocktailNotesCard(cocktail: cocktail)
                }
                .padding(.horizontal)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
        }
        .scrollContentBackground(.hidden)
        .toolbar { toolbarContent }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .automatic) {
            Button {
                withAnimation {
                    cocktail.isFavourite.toggle()
                }
            } label: {
                Label(
                    cocktail.isFavourite ? "Remove from Favourites" : "Add to Favourites",
                    systemImage: cocktail.isFavourite ? "star.fill" : "star"
                )
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: cocktail.isFavourite)
            }
            .foregroundStyle(cocktail.isFavourite ? .yellow : .primary)
            .sensoryFeedback(.impact(weight: .light), trigger: cocktail.isFavourite)
        }

        ToolbarItem(placement: .automatic) {
            CocktailShareLink(cocktail: cocktail)
        }

        if let onDone, !isEditing {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .close) { onDone() }
            }
        }

        ToolbarSpacer()

        ToolbarItem(placement: .confirmationAction) {
            Button("Edit", systemImage: "pencil") { isEditing = true }
        }
    }
}

// MARK: - Sections

private struct CocktailDetailArtwork: View {
    let cocktail: Cocktail

    var body: some View {
        if cocktail.displayImage.isCustom {
            cocktail.displayImage.view(placeholder: cocktail.glass.imageNameFilled)
                .scaledToFill()
                .frame(width: 190, height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                .padding(8)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40, style: .continuous))
        } else {
            // Same upward nudge as the cell artwork, which reads low when centered.
            cocktail.displayImage.view(placeholder: cocktail.glass.imageNameFilled)
                .scaledToFit()
                .frame(width: 180, height: 180)
                .offset(y: -9)
        }
    }
}

private struct CocktailDetailTitle: View {
    let cocktail: Cocktail

    var body: some View {
        VStack(spacing: 8) {
            (cocktail.name.isEmpty ? Text("Unnamed Cocktail") : Text(cocktail.name))
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            HStack(spacing: 5) {
                Image(cocktail.source.imageName)
                    .resizable()
                    .scaledToFit()
                    .scaledFrame(20, relativeTo: .callout)
                    .accessibilityHidden(true)
                Text(cocktail.source.localizedName)
                    .font(.callout)
            }
            .foregroundStyle(.secondary)
            .font(.subheadline)
        }
    }
}

private struct CocktailPropertiesPill: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let cocktail: Cocktail

    var body: some View {
        Group {
            // Stacked at accessibility sizes rather than squeezing the labels
            // into thirds of the width.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 12) {
                    propertyPill(imageName: cocktail.glass.imageNameEmpty, label: cocktail.glass.localizedName)
                    propertyPill(imageName: cocktail.ice.imageName, label: cocktail.ice.localizedName)
                    propertyPill(imageName: cocktail.method.customImageName, label: cocktail.method.localizedName)
                }
                .padding(.vertical, 16)
                .glassEffect(in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            } else {
                HStack(spacing: 0) {
                    propertyPill(imageName: cocktail.glass.imageNameEmpty, label: cocktail.glass.localizedName)
                    Divider().frame(height: 16)
                    propertyPill(imageName: cocktail.ice.imageName, label: cocktail.ice.localizedName)
                    Divider().frame(height: 16)
                    propertyPill(imageName: cocktail.method.customImageName, label: cocktail.method.localizedName)
                }
                .padding(.vertical, 16)
                .glassEffect()
            }
        }
        .font(.subheadline)
        .foregroundStyle(.primary)
    }

    private func propertyPill(imageName: String, label: String) -> some View {
        HStack(spacing: 6) {
            Image(imageName)
                .resizable()
                .scaledToFit()
                .scaledFrame(16, relativeTo: .subheadline)
                .accessibilityHidden(true)
            Text(label)
        }
        .frame(maxWidth: .infinity)
    }
}

/// The core ingredients card (always shown) or the garnish card (only when
/// the recipe has garnishes).
private struct CocktailIngredientsCard: View {
    let cocktail: Cocktail
    let role: IngredientRole

    var body: some View {
        let ingredients = role == .core ? cocktail.coreIngredients : cocktail.garnishIngredients

        if role == .core || !ingredients.isEmpty {
            CocktailSectionCard(title: role == .core ? "Ingredients" : "Garnish") {
                if !ingredients.isEmpty {
                    VStack(spacing: 16) {
                        ForEach(ingredients) { ingredientRow(for: $0) }
                    }
                } else {
                    Text("No ingredients provided.")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func ingredientRow(for item: RecipeIngredient) -> some View {
        HStack(spacing: 12) {
            if let ing = item.ingredient {
                ing.displayImage.view(placeholder: ing.type.imageName)
                    .scaledToFit()
                    .scaledFrame(30)
            }

            HStack(alignment: .center, spacing: 6) {
                if let amountText = item.unit.amountLabel(item.amount) {
                    Text(amountText)
                        .bold()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.ingredient?.localizedName ?? "")
                    if !item.note.isEmpty {
                        Text(item.note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
        }
    }
}

private struct CocktailNotesCard: View {
    let cocktail: Cocktail

    var body: some View {
        if !cocktail.notes.isEmpty {
            CocktailSectionCard(title: "Notes") {
                Text(cocktail.notes)
                    .lineSpacing(6)
            }
        }
    }
}

/// Its own view so the recipe is only re-encoded for sharing when the
/// fields it reads change, not on every detail view update.
private struct CocktailShareLink: View {
    let cocktail: Cocktail

    var body: some View {
        if let shareItem = CocktailTransferable(cocktail: cocktail) {
            ShareLink(item: shareItem, preview: SharePreview(cocktail.name, image: Image(cocktail.glass.imageNameEmpty)))
        }
    }
}

#Preview(traits: .sampleData) {
    NavigationStack {
        CocktailDetailView(cocktail: PreviewSampleData.mockCocktail)
    }
}
