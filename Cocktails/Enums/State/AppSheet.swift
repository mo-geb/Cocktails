import SwiftUI

enum AppSheet: Identifiable {
    case settings
    case importLibrary
    case receivedRecipes(URL)
    case addIngredient(name: String?)
    case editIngredient(Ingredient)
    case cocktailsWithIngredient(Ingredient)
    case newCocktail(CocktailDraft)

    var id: String {
        switch self {
        case .settings: return "settings"
        case .importLibrary: return "importLibrary"
        case .receivedRecipes(let url): return "receivedRecipes-\(url.absoluteString)"
        case .addIngredient(let name): return "addIngredient-\(name ?? "")"
        case .editIngredient(let ingredient): return "editIngredient-\(ingredient.id)"
        case .cocktailsWithIngredient(let ingredient): return "cocktailsWithIngredient-\(ingredient.id)"
        case .newCocktail: return "newCocktail"
        }
    }
}
