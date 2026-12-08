import SwiftUI

struct IngredientRowEditSheet: View {
    @Binding var draft: RecipeIngredientDraft
    /// Removes this row from the recipe. The visible alternative to swiping the row.
    var onRemove: (() -> Void)? = nil

    @State private var showPicker = false
    @State private var detent: PresentationDetent = .medium
    @Environment(\.dismiss) private var dismiss

    private var isEmpty: Bool { draft.ingredient.name.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ingredientHero
                    measurementCard
                    noteCard
                    if let onRemove {
                        Button("Remove from Recipe", role: .destructive, action: onRemove)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                    }
                }
                .padding()
                .padding(.top, 8)
            }
            .background(Color(.systemGroupedBackground))
            .scrollDismissesKeyboard(.interactively)
            .dismissKeyboardOnTap()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { dismiss() }
                }
            }
            .navigationDestination(isPresented: $showPicker) {
                IngredientPickerView(
                    selection: $draft.ingredient,
                    onPicked: { showPicker = false },
                    detent: $detent
                )
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .presentationDragIndicator(.visible)
    }

    // MARK: - Hero

    private var ingredientHero: some View {
        Button { showPicker = true } label: {
            HStack(spacing: 16) {
                draft.ingredient.displayImage
                    .view(placeholder: draft.ingredient.type.imageName)
                    .scaledToFit()
                    .scaledFrame(64, relativeTo: .title3)

                VStack(alignment: .leading, spacing: 3) {
                    (isEmpty ? Text("Select ingredient") : Text(draft.ingredient.localizedName))
                        .font(.title3.bold())
                        .foregroundStyle(isEmpty ? Color.accentColor : Color.primary)

                    Text("Tap to change")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardBackground(cornerRadius: CornerRadius.smallCard)
    }

    // MARK: - Measurement

    private var measurementCard: some View {
        HStack {
            Text("Amount")
            Spacer()
            if draft.unit.takesAmount {
                TextField("0", value: Binding(
                    get: { draft.amount ?? 0.0 },
                    set: { draft.amount = $0 == 0 ? nil : $0 }
                ), format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .fixedSize()
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(Color(.tertiarySystemFill), in: Capsule())
            }

            Picker("", selection: $draft.unit) {
                ForEach(MeasurementUnit.allCases) { unit in
                    Text(unit.localizedName).tag(unit)
                }
            }
            .labelsHidden()
            .fixedSize()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .cardBackground(cornerRadius: CornerRadius.smallCard)
        .onChange(of: draft.unit) {
            if !draft.unit.takesAmount { draft.amount = nil }
        }
    }

    // MARK: - Note

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Note")
                .foregroundStyle(.secondary)
                .font(.subheadline)
                .padding(.horizontal, 16)
                .padding(.top, 13)
                .padding(.bottom, 6)

            Divider().padding(.leading, 16)

            TextField("e.g. Sweet Vermouth, fresh-squeezed", text: $draft.note, axis: .vertical)
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
        }
        .cardBackground(cornerRadius: CornerRadius.smallCard)
    }
}

#Preview(traits: .sampleData) {
    @Previewable @State var draft = RecipeIngredientDraft()
    IngredientRowEditSheet(draft: $draft, onRemove: {})
}
