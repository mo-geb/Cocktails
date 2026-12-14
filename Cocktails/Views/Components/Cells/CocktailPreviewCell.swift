import SwiftUI

struct CocktailPreviewCell: View {
    let dto: CocktailDTO
    let isSelected: Bool
    let isImported: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            CocktailCard(
                name: dto.name,
                caption: cocktailMetaLine(glass: dto.glass, ice: dto.ice, method: dto.method),
                image: dto.displayImage,
                placeholder: dto.glass.imageNameFilled,
                isOutlined: isSelected,
                isFrosted: isImported
            ) {
                HStack {
                    Spacer()
                    SelectionMark(isSelected: isImported || isSelected, isDisabled: isImported)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isImported)
        .accessibilityAddTraits(isSelected && !isImported ? .isSelected : [])
        .accessibilityValue(isImported ? Text("Imported") : Text(verbatim: ""))
    }
}

#Preview {
    let dto = CocktailDTO(
        name: "Espresso Martini",
        imageName: nil,
        glass: .martini,
        method: .shake,
        ice: .none,
        ingredients: [],
        garnishes: nil,
        notes: nil
    )
    ScrollView {
        AdaptiveGrid(.cocktails) {
            CocktailPreviewCell(dto: dto, isSelected: false, isImported: false) {}
            CocktailPreviewCell(dto: dto, isSelected: true, isImported: false) {}
            CocktailPreviewCell(dto: dto, isSelected: false, isImported: true) {}
        }
        .padding()
    }
    .background(Color(.systemGroupedBackground))
}
