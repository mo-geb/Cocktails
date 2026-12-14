import Foundation
import SwiftData

@Model
final class Cocktail {
    var id: UUID = UUID()
    var name: String = ""

    var glass: GlassType = GlassType.rocks
    var method: PreparationMethod = PreparationMethod.build
    var ice: IceType = IceType.cubed
    var source: RecipeSource = RecipeSource.custom
    var isFavourite: Bool = false

    var notes: String = ""

    @Attribute(.externalStorage) var imageData: Data?
    var imageName: String?

    @Relationship(deleteRule: .cascade, inverse: \RecipeIngredient.cocktail) var ingredients: [RecipeIngredient]?

    init(name: String = "",
         notes: String = "",
         glass: GlassType = .rocks,
         method: PreparationMethod = .build,
         ice: IceType = .cubed,
         source: RecipeSource = .custom,
         imageData: Data? = nil,
         imageName: String? = nil,
         ingredients: [RecipeIngredient] = []) {
        self.name = name
        self.notes = notes
        self.glass = glass
        self.method = method
        self.ice = ice
        self.source = source
        self.imageData = imageData
        self.imageName = imageName
        self.ingredients = ingredients
    }
}

struct CocktailDraft: Hashable {
    var name: String = ""

    var glass: GlassType = .rocks
    var method: PreparationMethod = .build
    var ice: IceType = .cubed
    var source: RecipeSource = .custom
    var isFavourite: Bool = false

    var notes: String = ""

    var imageData: Data? = nil
    var imageName: String? = nil

    var ingredients: [RecipeIngredientDraft] = []

    init(from cocktail: Cocktail? = nil) {
        guard let cocktail else { return }
        name = cocktail.name
        notes = cocktail.notes
        glass = cocktail.glass
        method = cocktail.method
        ice = cocktail.ice
        source = cocktail.source
        isFavourite = cocktail.isFavourite
        imageData = cocktail.imageData
        imageName = cocktail.imageName
        ingredients = cocktail.orderedIngredients.map { RecipeIngredientDraft(from: $0) }
    }
}

extension Cocktail {
    /// All recipe rows in the order the user arranged them.
    var orderedIngredients: [RecipeIngredient] {
        (ingredients ?? []).sorted { $0.sortOrder < $1.sortOrder }
    }

    var coreIngredients: [RecipeIngredient] {
        orderedIngredients.filter { $0.role == .core }
    }

    var garnishIngredients: [RecipeIngredient] {
        orderedIngredients.filter { $0.role == .garnish }
    }

    var missingCoreIngredients: [RecipeIngredient] {
        coreIngredients.filter { $0.ingredient?.isStocked != true }
    }

    var isMakeable: Bool {
        !coreIngredients.isEmpty && missingCoreIngredients.isEmpty
    }
}

// MARK: - Saving

extension CocktailDraft {
    /// Inserts a new cocktail built from this draft.
    @discardableResult
    func insertCocktail(into context: ModelContext) -> Cocktail {
        let cocktail = Cocktail(name: name.trimmingCharacters(in: .whitespaces))
        context.insert(cocktail)
        apply(to: cocktail, in: context)
        return cocktail
    }

    /// Writes this draft over `cocktail`, replacing its recipe rows.
    func apply(to cocktail: Cocktail, in context: ModelContext) {
        cocktail.name = name.trimmingCharacters(in: .whitespaces)
        cocktail.notes = notes
        cocktail.glass = glass
        cocktail.method = method
        cocktail.ice = ice
        cocktail.source = source
        cocktail.isFavourite = isFavourite
        cocktail.imageData = imageData
        cocktail.imageName = imageName

        for existing in cocktail.ingredients ?? [] {
            context.delete(existing)
        }
        cocktail.ingredients = []

        // The draft's order is the source of truth (it reflects any
        // drag-to-reorder), so each row's position becomes its sort order.
        // Rows without a chosen ingredient are dropped.
        for (position, row) in ingredients.enumerated() where !row.ingredient.name.isEmpty {
            let item = RecipeIngredient(
                amount: row.amount ?? 0,
                unit: row.unit,
                note: row.note,
                role: row.role,
                sortOrder: position,
                ingredient: row.ingredient.findOrInsert(in: context)
            )
            item.cocktail = cocktail
            context.insert(item)
        }
    }
}
