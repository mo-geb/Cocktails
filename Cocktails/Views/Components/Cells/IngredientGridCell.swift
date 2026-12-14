import SwiftUI
import SwiftData

struct IngredientGridCell: View {
    let ingredient: Ingredient
    var onShowCocktails: (() -> Void)? = nil
    var onEdit: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil

    var body: some View {
        Button {
            ingredient.isStocked.toggle()
        } label: {
            IngredientCard(name: ingredient.localizedName, isDimmed: !ingredient.isStocked) {
                ingredient.displayImage.view(placeholder: ingredient.type.imageName)
                    .scaledToFit()
                    .padding(4)
            }
            .contentShape(RoundedRectangle(cornerRadius: CornerRadius.smallCard, style: .continuous))
            // Moves the card as one unit when the stocked-first sort repositions
            // it. Without this the name and artwork interpolate their own frames
            // and drift apart from the card. Not `drawingGroup()`: that renders
            // every cell offscreen through Metal as it scrolls into view, which
            // makes scrolling stutter.
            .geometryGroup()
            .accessibilityElement(children: .combine)
        }
        // A button that flips stock, so VoiceOver announces it as a toggle.
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(ingredient.isStocked ? Text("Stocked") : Text("Not stocked"))
        .sensoryFeedback(.impact(weight: .medium), trigger: ingredient.isStocked)
        .buttonStyle(.plain)
        .contextMenu {
            if let onShowCocktails {
                Button(action: onShowCocktails) {
                    Label("View Cocktails", systemImage: "wineglass")
                }
            }
            Button {
                onEdit?()
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            if let onDelete {
                Button(role: .destructive, action: onDelete) {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }
}

/// The ingredient tile used across the app: artwork above a name on a white
/// card. Unstocked ingredients are dimmed.
struct IngredientCard<Art: View>: View {
    let name: String
    var isDimmed = false
    @ViewBuilder var art: () -> Art

    /// Width ÷ height of the whole card, matching the cocktail cards.
    private static var aspectRatio: CGFloat { 0.86 }
    private static var inset: CGFloat { 4 }

    var body: some View {
        IngredientCardLayout(aspectRatio: Self.aspectRatio, inset: Self.inset) {
            art()
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .grayscale(isDimmed ? 1 : 0)
                .opacity(isDimmed ? 0.35 : 1)

            Text(name)
                .font(.caption.bold())
                .foregroundStyle(isDimmed ? .secondary : .primary)
                .multilineTextAlignment(.center)
                // Let localized names grow vertically at every text size.
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
        }
        .padding(.all, Self.inset)
        .frame(maxWidth: .infinity)
        .cardBackground(cornerRadius: CornerRadius.smallCard)
    }
}

/// Gives the name its full height and the artwork the remaining space.
/// The card keeps the shared aspect ratio; only exceptionally long names
/// grow it taller.
private struct IngredientCardLayout: Layout {
    /// Width ÷ height of the card, including the `inset` padding around this layout.
    let aspectRatio: CGFloat
    let inset: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 72
        let textSize = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil))
        let ratioHeight = (width + inset * 2) / aspectRatio - inset * 2
        return CGSize(width: width, height: max(ratioHeight, textSize.height + 20))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let textSize = subviews[1].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        let artHeight = max(0, bounds.height - textSize.height)
        subviews[0].place(
            at: CGPoint(x: bounds.midX, y: bounds.minY),
            anchor: .top,
            proposal: ProposedViewSize(width: bounds.width, height: artHeight)
        )
        subviews[1].place(
            at: CGPoint(x: bounds.minX, y: bounds.minY + artHeight),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: textSize.height)
        )
    }
}

/// The tile offered when a search matches no ingredient, for creating one.
func addIngredientCell(name: String) -> some View {
    IngredientCard(name: name) {
        Image(systemName: "plus.circle.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(.tint)
            .padding(12)
    }
    .overlay {
        RoundedRectangle(cornerRadius: CornerRadius.smallCard, style: .continuous)
            .strokeBorder(Color.accentColor.opacity(0.55), lineWidth: 1.5)
    }
}

#Preview(traits: .sampleData) {
    let ingredients = try! PreviewSampleData.container.mainContext.fetch(FetchDescriptor<Ingredient>())
    ingredients.prefix(3).forEach { $0.isStocked = true }
    return ScrollView {
        AdaptiveGrid(.ingredients) {
            ForEach(ingredients) { ingredient in
                IngredientGridCell(ingredient: ingredient)
            }
            addIngredientCell(name: "New")
        }
        .padding()
    }
    .background(Color(.systemGroupedBackground))
}
