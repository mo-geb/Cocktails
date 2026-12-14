import SwiftUI

/// The large cocktail image at the top of the detail view and the editor.
/// Both use this, so switching between them doesn't make the image jump.
struct CocktailHeroImage: View {
    let image: DisplayImageSource
    let placeholder: String

    var body: some View {
        if image.isCustom {
            image.view(placeholder: placeholder)
                .scaledToFill()
                .frame(width: 190, height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                .padding(8)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40, style: .continuous))
        } else {
            // Nudged up like the cell artwork, which reads low when centred.
            image.view(placeholder: placeholder)
                .scaledToFit()
                .frame(width: 180, height: 180)
                .offset(y: -9)
        }
    }
}
