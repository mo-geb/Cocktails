import SwiftUI

struct IngredientImagePickerSheet: View {
    @Binding var selectedImageName: String?
    @Environment(\.dismiss) private var dismiss

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(CocktailImporter.availableIngredientImageNames, id: \.self) { name in
                        imageCell(name: name)
                    }
                }
                .padding()
            }
            .navigationTitle("Choose Image")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                if selectedImageName != nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Use Default") {
                            selectedImageName = nil
                            dismiss()
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func imageCell(name: String) -> some View {
        let isSelected = selectedImageName == name
        Button {
            selectedImageName = name
            dismiss()
        } label: {
            Image("Ingredient/" + name, label: Text(Self.label(for: name)))
                .resizable()
                .scaledToFit()
                .padding(8)
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .background(isSelected ? Color.accentColor.opacity(0.15) : Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: CornerRadius.control))
                .overlay(
                    RoundedRectangle(cornerRadius: CornerRadius.control)
                        .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 2.5)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// The image names are ingredient ids, so use that ingredient's localized name.
    private static func label(for name: String) -> String {
        let key = "ingredient.\(name)"
        let localized = String(localized: String.LocalizationValue(key))
        return localized == key ? name.replacingOccurrences(of: "_", with: " ") : localized
    }
}
