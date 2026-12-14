import Foundation
import SwiftData

protocol IngredientNaming {
    var id: String { get }
    var name: String { get }
}

extension IngredientNaming {
    var localizedName: String {
        let key = "ingredient.\(id)"
        let localized = String(localized: String.LocalizationValue(key))
        return localized == key ? name : localized
    }
}

@Model
final class Ingredient: IngredientNaming {
    var id: String = UUID().uuidString
    var name: String = ""
    var type: IngredientType = IngredientType.other
    var isStocked: Bool = false
    var imageName: String? = nil

    @Relationship(deleteRule: .cascade, inverse: \RecipeIngredient.ingredient) var usages: [RecipeIngredient]?

    init(id: String = UUID().uuidString, name: String = "", type: IngredientType = .other, isStocked: Bool = false, imageName: String? = nil) {
        self.id = id
        self.name = name
        self.type = type
        self.isStocked = isStocked
        self.imageName = imageName
    }
}

extension Ingredient {
    /// Distinct cocktails that use this ingredient, sorted by name.
    var cocktails: [Cocktail] {
        var seen = Set<UUID>()
        return (usages ?? [])
            .compactMap(\.cocktail)
            .filter { seen.insert($0.id).inserted }
            .sorted(using: KeyPathComparator(\.name, comparator: .localizedStandard))
    }
}

struct IngredientDraft: Hashable, IngredientNaming {
    var id: String
    var name: String = ""
    var type: IngredientType = .other
    var imageName: String? = nil

    init(id: String = UUID().uuidString, name: String = "", type: IngredientType = .other, imageName: String? = nil) {
        self.id = id
        self.name = name
        self.type = type
        self.imageName = imageName
    }

    init(from ingredient: Ingredient) {
        self.id = ingredient.id
        self.name = ingredient.name
        self.type = ingredient.type
        self.imageName = ingredient.imageName
    }
}

extension IngredientDraft {
    /// The stored ingredient with this draft's id, updated to match the draft,
    /// or a new one inserted from it.
    func findOrInsert(in context: ModelContext) -> Ingredient {
        let id = id
        let request = FetchDescriptor<Ingredient>(predicate: #Predicate { $0.id == id })
        if let existing = try? context.fetch(request).first {
            existing.name = name
            existing.type = type
            existing.imageName = imageName
            return existing
        }
        let ingredient = Ingredient(id: id, name: name, type: type)
        context.insert(ingredient)
        return ingredient
    }
}
