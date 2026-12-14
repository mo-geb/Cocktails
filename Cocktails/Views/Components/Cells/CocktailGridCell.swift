import SwiftUI
import SwiftData

struct CocktailGridCell: View {
    let cocktail: Cocktail
    var footerLabel: String? = nil
    var isSelected: Bool = false
    var isSelecting: Bool = false
    /// Off where the surrounding screen already names the source, such as a
    /// list grouped by source.
    var showsSource: Bool = true
    var onDelete: (() -> Void)? = nil
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            CocktailCard(
                name: cocktail.name,
                caption: footerLabel ?? cocktailMetaLine(glass: cocktail.glass, ice: cocktail.ice, method: cocktail.method),
                image: cocktail.displayImage,
                placeholder: cocktail.glass.imageNameFilled,
                isOutlined: isSelecting && isSelected
            ) {
                HStack(alignment: .top) {
                    sourceBadge
                    Spacer(minLength: 0)
                    if isSelecting {
                        SelectionMark(isSelected: isSelected)
                    } else if cocktail.isFavourite {
                        Image(systemName: "star.fill")
                            .font(.subheadline)
                            .foregroundStyle(.yellow)
                            .accessibilityLabel(Text("Favourite"))
                            .transition(.symbolEffect)
                            .padding(8)
                    }
                }
            }
        }
        .accessibilityAddTraits(isSelecting && isSelected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isSelected)
        .sensoryFeedback(.impact(weight: .light), trigger: cocktail.isFavourite)
        .buttonStyle(.plain)
        .contextMenu {
            if !isSelecting {
                Button {
                    withAnimation {
                        cocktail.isFavourite.toggle()
                    }
                } label: {
                    Label(
                        cocktail.isFavourite ? "Remove from Favourites" : "Add to Favourites",
                        systemImage: cocktail.isFavourite ? "star.slash" : "star"
                    )
                }
                if let onDelete {
                    Button(role: .destructive, action: onDelete) {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
        }
    }

    /// Your own recipes need no badge; only library sources are marked.
    @ViewBuilder
    private var sourceBadge: some View {
        if showsSource && cocktail.source != .custom {
            // Laid out exactly like the favourite star so the two mirror each
            // other: a hidden star reserves the same box, and the logo is
            // centred on it. The logos fill only about 70% of their canvas,
            // so they're scaled up to match the star's visible size.
            Image(systemName: "star.fill")
                .font(.subheadline)
                .hidden()
                .overlay {
                    Image(cocktail.source.imageName)
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(1.2)
                        .accessibilityLabel(Text(cocktail.source.localizedName))
                }
                .padding(8)
        }
    }
}

func addCocktailCell(name: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        VStack(spacing: 3) {
            Image(systemName: "plus.circle.fill")
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(.tint)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(height: CocktailArtWell.height)
                .padding(.bottom, 8)
            Text(name)
                .font(.headline)
                .multilineTextAlignment(.center)
                .lineLimit(1, atAccessibilitySizes: 3)
            Text("Add Cocktail")
                .font(.caption)
                .foregroundStyle(.tint)
        }
        .padding(8)
        .padding(.bottom, 6)
        .contentShape(Rectangle())
        .frame(maxWidth: .infinity)
        .cardBackground(cornerRadius: CornerRadius.card)
        .overlay {
            RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.55), lineWidth: 1.5)
        }
        .accessibilityElement(children: .combine)
    }
    .buttonStyle(.plain)
}

#Preview(traits: .sampleData) {
    let cocktails = PreviewSampleData.mockCocktails
    cocktails.first?.isFavourite = true
    return ScrollView {
        AdaptiveGrid(.cocktails) {
            ForEach(cocktails) { cocktail in
                CocktailGridCell(cocktail: cocktail, onDelete: {}) {}
            }
            CocktailGridCell(
                cocktail: PreviewSampleData.mockCocktail,
                footerLabel: "Missing: Kahlúa",
                onDelete: {}
            ) {}
            addCocktailCell(name: "New Cocktail") {}
        }
        .padding()
    }
    .background(Color(.systemGroupedBackground))
}

