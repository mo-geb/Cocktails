import SwiftUI

/// The cocktail tile used across the app: artwork on a drink-tinted well,
/// the name and a caption line. Callers wrap it in a button and pass badges
/// to lay over the top of the artwork.
struct CocktailCard<Badges: View>: View {
    let name: String
    let caption: String
    let image: DisplayImageSource
    /// The glass illustration shown when there's no artwork.
    let placeholder: String
    /// Outlines the card, as for a selected tile.
    var isOutlined = false
    /// Frosts the card, as for a tile that can no longer be chosen.
    var isFrosted = false
    @ViewBuilder var badges: () -> Badges

    @State private var tint: Color?

    private let shape = RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous)

    var body: some View {
        VStack(spacing: 3) {
            CocktailArtWell(image: image, placeholder: placeholder, tint: tint)
                .overlay(alignment: .top) { badges() }
                .padding(.bottom, 8)

            Text(name)
                .font(.headline)
                .multilineTextAlignment(.center)
                .lineLimit(1, atAccessibilitySizes: 3)

            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1, atAccessibilitySizes: 2)
        }
        .padding(8)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity)
        .cardBackground()
        .overlay {
            if isFrosted {
                shape.fill(.thinMaterial)
            } else if isOutlined {
                shape.strokeBorder(Color.accentColor, lineWidth: 2.5)
            }
        }
        .contentShape(shape)
        .accessibilityElement(children: .combine)
        .task(id: name) {
            let image = image
            let placeholder = placeholder
            tint = await Task.detached(priority: .background) {
                image.dominantColor(placeholderName: placeholder)
            }.value
        }
    }
}

/// The round checkbox in the corner of a selectable tile. Hidden from
/// VoiceOver, which announces the tile's selected trait instead.
struct SelectionMark: View {
    let isSelected: Bool
    /// Greys the mark out, as for a tile that's already been imported.
    var isDisabled = false

    var body: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .font(.title2)
            .foregroundStyle(isDisabled ? Color.secondary : isSelected ? Color.accentColor : Color.primary.opacity(0.3))
            .accessibilityHidden(true)
            .contentTransition(.symbolEffect(.replace))
            .animation(.default, value: isSelected)
            .padding(8)
    }
}

/// "Martini · No Ice · Shake": the caption under a cocktail's name in grid
/// cells, mirroring the glass / ice / method pill on the detail view.
func cocktailMetaLine(glass: GlassType, ice: IceType, method: PreparationMethod) -> String {
    [glass.localizedName, ice.localizedName, method.localizedName].joined(separator: " · ")
}
