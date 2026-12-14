import SwiftUI
import SwiftData
import PhotosUI

struct CocktailEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var draft: CocktailDraft
    @State private var backgroundColor: Color?
    @State private var photoItem: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var ingredientPickerIndex: Int?
    /// A row the user removed from its edit sheet; deleted once the sheet has
    /// closed, since the sheet is still bound to the row while it dismisses.
    @State private var pendingRemovalID: RecipeIngredientDraft.ID?
    @State private var showDeleteConfirmation = false
    @State private var saveHapticTrigger = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case name, notes
    }

    private let originalCocktail: Cocktail?
    /// Snapshot of the draft at open time, used to detect whether the user changed anything.
    private let initialDraft: CocktailDraft
    private let onFinish: (() -> Void)?
    private let onSave: ((Cocktail) -> Void)?
    /// When embedded in CocktailDetailView, the detail view owns the gradient
    /// background; colour updates are written there instead of rendering our own.
    private let externalBackground: Binding<Color?>?

    private var background: Binding<Color?> {
        externalBackground ?? $backgroundColor
    }

    init(cocktail: Cocktail, backgroundColor: Binding<Color?>? = nil, onFinish: (() -> Void)? = nil) {
        self.originalCocktail = cocktail
        self.onFinish = onFinish
        self.onSave = nil
        self.externalBackground = backgroundColor
        let draft = CocktailDraft(from: cocktail)
        self.initialDraft = draft
        self._draft = State(initialValue: draft)
        self._backgroundColor = State(initialValue: draft.artworkTint)
    }

    init(draft: CocktailDraft = CocktailDraft(), onSave: ((Cocktail) -> Void)? = nil) {
        self.originalCocktail = nil
        self.onFinish = nil
        self.onSave = onSave
        self.externalBackground = nil
        self.initialDraft = draft
        self._draft = State(initialValue: draft)
        self._backgroundColor = State(initialValue: draft.artworkTint)
    }

    /// Returns to the detail view when editing in place; otherwise dismisses the sheet.
    private func finish() {
        if let onFinish { onFinish() } else { dismiss() }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                imageSection
                nameField
                propertiesCard
                ingredientListCard(title: "Ingredients", role: .core)
                ingredientListCard(title: "Garnish", role: .garnish)
                notesCard
                if originalCocktail != nil {
                    deleteButton
                }
            }
            .padding(.horizontal)
            .padding(.top, 12)
            .padding(.bottom, 20)
        }
        .scrollContentBackground(.hidden)
        // Enables swipe-to-delete on the ingredient rows inside this scroll view.
        .swipeActionsContainer()
        .scrollDismissesKeyboard(.interactively)
        .background {
            if externalBackground == nil {
                CocktailGradientBackground(backgroundColor: background.wrappedValue)
            }
        }
        .toolbar { toolbarContent }
        .sensoryFeedback(.success, trigger: saveHapticTrigger)
        .onChange(of: draft.glass) { updateBackground() }
        .onChange(of: draft.imageData) { updateBackground() }
        // Restarts (cancelling the previous load) whenever another photo is picked.
        .task(id: photoItem) { await loadPhoto() }
        .onAppear { updateBackground() }
        .sheet(isPresented: .init(presence: $ingredientPickerIndex), onDismiss: removePendingIngredient) {
            if let index = ingredientPickerIndex, index < draft.ingredients.count {
                IngredientRowEditSheet(draft: $draft.ingredients[index]) {
                    pendingRemovalID = draft.ingredients[index].id
                    ingredientPickerIndex = nil
                }
            }
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var imageSection: some View {
        Group {
            // With a custom photo, tapping offers Choose/Remove (as in Contacts);
            // otherwise it goes straight to the photo picker.
            if draft.displayImage.isCustom {
                Menu {
                    Button("Choose Photo", systemImage: "photo") { showPhotoPicker = true }
                    Button("Remove Photo", systemImage: "trash", role: .destructive) {
                        photoItem = nil
                        draft.imageData = nil
                    }
                } label: {
                    imageLabel
                }
            } else {
                Button { showPhotoPicker = true } label: { imageLabel }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(draft.displayImage.isCustom ? "Edit Photo" : "Add Photo"))
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoItem, matching: .images)
    }

    private var imageLabel: some View {
        ZStack(alignment: .bottomTrailing) {
            if draft.displayImage.isCustom {
                draft.displayImage.view(placeholder: draft.glass.imageNameFilled)
                    .scaledToFill()
                    .frame(width: 190, height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                    .padding(8)
                    .glassEffect(in: RoundedRectangle(cornerRadius: 40, style: .continuous))
            } else {
                // Matches the detail view so the edit cross-fade doesn't jump.
                draft.displayImage.view(placeholder: draft.glass.imageNameFilled)
                    .scaledToFit()
                    .frame(width: 180, height: 180)
                    .offset(y: -9)
            }

            Image(systemName: "camera.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(7)
                .background(.thinMaterial, in: Circle())
                .offset(x: 2, y: 2)
        }
    }

    @ViewBuilder
    private var nameField: some View {
        TextField("Cocktail Name", text: $draft.name)
            .font(.largeTitle.bold())
            .multilineTextAlignment(.center)
            .padding(.horizontal)
            .submitLabel(.done)
            .focused($focusedField, equals: .name)
    }

    @ViewBuilder
    private var propertiesCard: some View {
        VStack(spacing: 0) {
            propertyChipRow(title: "Glass") {
                ForEach(GlassType.allCases) { type in
                    chip(label: type.localizedName, imageName: type.imageNameEmpty, isSelected: draft.glass == type) {
                        draft.glass = type
                    }
                }
            }

            Divider().padding(.leading, 20)

            propertyChipRow(title: "Method") {
                ForEach(PreparationMethod.allCases) { method in
                    chip(label: method.localizedName, imageName: method.customImageName, isSelected: draft.method == method) {
                        draft.method = method
                    }
                }
            }

            Divider().padding(.leading, 20)

            propertyChipRow(title: "Ice") {
                ForEach(IceType.allCases) { ice in
                    chip(label: ice.localizedName, imageName: ice.imageName, isSelected: draft.ice == ice) {
                        draft.ice = ice
                    }
                }
            }
        }
        .glassEffect(in: RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous))
    }

    @ViewBuilder
    private func propertyChipRow<Content: View>(title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    content()
                }
                .padding(.horizontal, 20)
            }
        }
        .padding(.vertical, 14)
    }

    private func chip(label: String, imageName: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(imageName)
                    .resizable()
                    .scaledToFit()
                    .scaledFrame(22, relativeTo: .caption2)
                    .accessibilityHidden(true)
                Text(label)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background {
                RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.12) : Color.clear)
            }
            .overlay {
                RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func ingredientListCard(title: LocalizedStringKey, role: IngredientRole) -> some View {
        let roleIngredients = draft.ingredients.filter { $0.role == role }

        CocktailSectionCard {
            HStack {
                Text(title)
                    .sectionTitleStyle()
                Spacer()
                Button(role == .garnish ? "Add Garnish" : "Add Ingredient", systemImage: "plus.circle.fill") {
                    addIngredient(role: role)
                }
                .labelStyle(.iconOnly)
                .font(.title3)
            }
        } content: {
            if roleIngredients.isEmpty {
                Text("None added yet.")
                    .foregroundStyle(.secondary)
                    .font(.subheadline)
            } else {
                // Each card is its own reorder container, so rows only
                // reorder within their own role.
                VStack(spacing: 14) {
                    ForEach(roleIngredients) { item in
                        // Each reorderable item must be a single view, so the
                        // divider lives inside the item rather than between items.
                        VStack(spacing: 14) {
                            if item.id != roleIngredients.first?.id {
                                Divider().padding(.leading, 42)
                            }
                            if let index = draft.ingredients.firstIndex(where: { $0.id == item.id }) {
                                // Swipe is attached to the row, not the item, so the
                                // divider above stays put while the row slides.
                                ingredientRow(item: $draft.ingredients[index], index: index)
                                    .swipeActions {
                                        Button(role: .destructive) {
                                            withAnimation {
                                                draft.ingredients.removeAll { $0.id == item.id }
                                            }
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                    }
                    .reorderable()
                }
                .reorderContainer(for: RecipeIngredientDraft.self) { difference in
                    moveIngredients(difference, role: role)
                }
            }
        }
    }

    @ViewBuilder
    private func ingredientRow(item: Binding<RecipeIngredientDraft>, index: Int) -> some View {
        let ingredient = item.wrappedValue
        let isEmpty = ingredient.ingredient.name.isEmpty

        Button {
            ingredientPickerIndex = index
        } label: {
            HStack(spacing: 12) {
                if isEmpty {
                    Image(systemName: "questionmark.circle.fill")
                        .resizable()
                        .scaledToFit()
                        .scaledFrame(38)
                        .foregroundStyle(.tint)
                } else {
                    ingredient.ingredient.displayImage
                        .view(placeholder: ingredient.ingredient.type.imageName)
                        .scaledToFit()
                        .scaledFrame(42)
                }

                VStack(alignment: .leading, spacing: 3) {
                    (isEmpty ? Text("Select ingredient…") : Text(ingredient.ingredient.localizedName))
                        .fontWeight(.medium)
                        .foregroundStyle(isEmpty ? Color.accentColor : Color.primary)

                    if !isEmpty {
                        ingredientSummary(for: ingredient)
                    }
                }

                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func ingredientSummary(for ingredient: RecipeIngredientDraft) -> some View {
        let amountText = ingredient.unit.amountLabel(ingredient.amount)
        let hasNote = !ingredient.note.isEmpty

        if amountText != nil || hasNote {
            HStack(spacing: 4) {
                if let amountText {
                    Text(amountText)
                }
                if amountText != nil && hasNote {
                    Text("·").foregroundStyle(.tertiary)
                }
                if hasNote {
                    Text(ingredient.note)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var deleteButton: some View {
        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Text("Delete Cocktail")
                .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 4)
        .confirmationDialog(
            "Delete \"\(originalCocktail?.name ?? "")\"?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let cocktail = originalCocktail {
                    modelContext.delete(cocktail)
                }
                dismiss()
            }
        }
    }

    @ViewBuilder
    private var notesCard: some View {
        CocktailSectionCard(title: "Notes") {
            TextField("Add preparation notes…", text: $draft.notes, axis: .vertical)
                .font(.body)
                .focused($focusedField, equals: .notes)
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(role: .cancel) { finish() }
        }

        ToolbarItem(placement: .confirmationAction) {
            Button(role: .confirm) { save() }
                .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty || hasIncompleteIngredient)
        }

        // Return in the multi-line notes field adds a line, so give it a way out.
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button(role: .confirm) { focusedField = nil }
        }
    }

    private var hasIncompleteIngredient: Bool {
        draft.ingredients.contains { $0.ingredient.name.isEmpty }
    }

    // MARK: - Actions

    private func updateBackground() {
        background.wrappedValue = draft.artworkTint
    }

    private func loadPhoto() async {
        guard let photoItem,
              let data = try? await photoItem.loadTransferable(type: Data.self),
              !Task.isCancelled else { return }
        draft.imageData = data
    }

    private func removePendingIngredient() {
        guard let id = pendingRemovalID else { return }
        pendingRemovalID = nil
        withAnimation {
            draft.ingredients.removeAll { $0.id == id }
        }
    }

    private func addIngredient(role: IngredientRole) {
        let count = draft.ingredients.filter { $0.role == role }.count
        draft.ingredients.append(RecipeIngredientDraft(role: role, sortOrder: count))
    }

    /// Applies a drag-to-reorder move within one card. `draft.ingredients`
    /// mixes both roles, so positions are resolved against the full array.
    private func moveIngredients(_ difference: ReorderDifference<RecipeIngredientDraft.ID, ReorderableSingleCollectionIdentifier>, role: IngredientRole) {
        let movingIDs = Set(difference.sources)
        guard !movingIDs.isEmpty else { return }

        let moved = draft.ingredients.filter { movingIDs.contains($0.id) }
        draft.ingredients.removeAll { movingIDs.contains($0.id) }

        let insertionIndex: Int
        switch difference.destination.position {
        case .before(let id):
            insertionIndex = draft.ingredients.firstIndex { $0.id == id } ?? draft.ingredients.endIndex
        case .end:
            // "End" means the end of this card, i.e. after its last row.
            insertionIndex = draft.ingredients.lastIndex { $0.role == role }
                .map { $0 + 1 } ?? draft.ingredients.endIndex
        }
        draft.ingredients.insert(contentsOf: moved, at: insertionIndex)
    }

    private func save() {
        saveHapticTrigger.toggle()
        if let cocktail = originalCocktail {
            update(cocktail)
            finish()
        } else {
            let cocktail = createNew()
            if let onSave { onSave(cocktail) } else { finish() }
        }
    }

    @discardableResult
    private func createNew() -> Cocktail {
        let cocktail = Cocktail(
            name: draft.name.trimmingCharacters(in: .whitespaces),
            notes: draft.notes,
            glass: draft.glass,
            method: draft.method,
            ice: draft.ice,
            source: draft.source,
            imageData: draft.imageData,
            imageName: draft.imageName
        )
        cocktail.isFavourite = draft.isFavourite
        modelContext.insert(cocktail)
        insertIngredients(for: draft.ingredients, into: cocktail)
        return cocktail
    }

    private func update(_ cocktail: Cocktail) {
        cocktail.name = draft.name.trimmingCharacters(in: .whitespaces)
        cocktail.notes = draft.notes
        cocktail.glass = draft.glass
        cocktail.method = draft.method
        cocktail.ice = draft.ice
        cocktail.isFavourite = draft.isFavourite
        // An edited imported recipe is no longer the original, so it becomes custom.
        // This keeps it from being matched (and replaced) by name on re-import.
        cocktail.source = draft != initialDraft ? .custom : draft.source
        cocktail.imageData = draft.imageData
        cocktail.imageName = draft.imageName

        for existing in cocktail.ingredients ?? [] {
            modelContext.delete(existing)
        }
        cocktail.ingredients = []
        insertIngredients(for: draft.ingredients, into: cocktail)
    }

    private func insertIngredients(for drafts: [RecipeIngredientDraft], into cocktail: Cocktail) {
        // The draft array order is the source of truth (it reflects any
        // drag-to-reorder), so persist each row's position as its sort order.
        for (position, d) in drafts.enumerated() {
            guard !d.ingredient.name.isEmpty else { continue }
            let ingredient = findOrCreate(d.ingredient)
            let item = RecipeIngredient(
                amount: d.amount ?? 0,
                unit: d.unit,
                note: d.note,
                role: d.role,
                sortOrder: position,
                ingredient: ingredient
            )
            item.cocktail = cocktail
            modelContext.insert(item)
        }
    }

    private func findOrCreate(_ draft: IngredientDraft) -> Ingredient {
        let id = draft.id
        let request = FetchDescriptor<Ingredient>(predicate: #Predicate { $0.id == id })
        if let existing = try? modelContext.fetch(request).first {
            existing.name = draft.name
            existing.type = draft.type
            existing.imageName = draft.imageName
            return existing
        }
        let ingredient = Ingredient(id: draft.id, name: draft.name, type: draft.type)
        modelContext.insert(ingredient)
        return ingredient
    }
}

#Preview(traits: .sampleData) {
    NavigationStack {
        CocktailEditView()
    }
}
