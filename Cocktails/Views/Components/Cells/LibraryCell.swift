import SwiftUI

struct LibraryCell: View {
    let source: RecipeSource
    let cocktailCount: Int

    @State private var accentColor: Color?

    var body: some View {
        ZStack(alignment: .bottom) {
            if let accentColor {
                LinearGradient(
                    colors: [
                        accentColor.adaptiveTint(lightOpacity: 0.35, darkOpacity: 0.5),
                        accentColor.adaptiveTint(lightOpacity: 0.1, darkOpacity: 0.2)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .clipShape(RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous))
            }

            VStack(spacing: 0) {
                Image(decorative: source.imageName)
                    .resizable()
                    .scaledToFit()
                    .padding(.horizontal, 12)
                    .padding(.bottom, -16)

                VStack(spacing: 0) {
                    Text(source.localizedName)
                        .font(.headline)
                        .padding(.bottom, 8)

                    HStack(spacing: 5) {
                        Image(decorative: "Glass/Filled/martini")
                            .resizable()
                            .scaledToFit()
                            .scaledFrame(12, relativeTo: .caption2)
                        Text("\(cocktailCount)")
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(cocktailCount) cocktails"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background((accentColor ?? .gray).adaptiveTint(lightOpacity: 0.3, darkOpacity: 0.45), in: Capsule())
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(0.8, contentMode: .fit)
        .cardBackground(cornerRadius: CornerRadius.card)
        .task(id: source.imageName) {
            let imageName = source.imageName
            accentColor = await Task.detached(priority: .background) {
                UIImage(named: imageName)?.dominantColor().map { Color($0) }
            }.value
        }
    }
}

#Preview {
    ScrollView {
        AdaptiveGrid(.libraries) {
            LibraryCell(source: .ebsInter2023, cocktailCount: 42)
            LibraryCell(source: .custom, cocktailCount: 7)
        }
        .padding()
    }
    .background(Color(.systemGroupedBackground))
}
