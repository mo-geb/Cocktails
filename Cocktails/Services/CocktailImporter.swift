import Foundation
import SwiftData
import OSLog

// MARK: - Importer

private let logger = Logger(subsystem: "dev.mog.cocktails", category: "CocktailImporter")

@MainActor
final class CocktailImporter {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    // MARK: - Use Cases

    @discardableResult
    func importIngredients() throws -> ImportResult {
        let dtos = try BundledLibrary.ingredients()
        var existingIngredients = try fetchExistingIngredientsMap()
        logger.info("Found \(dtos.count) ingredient DTOs; \(existingIngredients.count) already in store")

        let counts = insertMissingIngredients(dtos, into: &existingIngredients)
        try context.save()

        let result = ImportResult(ingredientsInserted: counts.inserted, ingredientsSkipped: counts.skipped)
        logger.info("Import complete:\n\(result.summary)")
        return result
    }

    @discardableResult
    func reimportEverything() throws -> ImportResult {
        // 1. Refresh metadata (name/type) of ingredients that already exist, matching
        //    by id against the bundle. Ingredients absent from the store are NOT
        //    inserted here — cocktail reimport below pulls in only the ones it needs.
        let existingIngredients = try fetchExistingIngredientsMap()
        var ingredientsUpdated = 0
        for dto in try BundledLibrary.ingredients() {
            guard let existing = existingIngredients[dto.id] else { continue }
            if existing.name != dto.name || existing.type != dto.type {
                existing.name = dto.name
                existing.type = dto.type
                ingredientsUpdated += 1
            }
        }
        logger.info("Ingredients refreshed — updated \(ingredientsUpdated)")

        // 2. Replace all bundle cocktails, preserving user favourites.
        let allCocktails = try context.fetch(FetchDescriptor<Cocktail>())
        var namesBySource: [RecipeSource: [String]] = [:]
        var favouriteNamesBySource: [RecipeSource: Set<String>] = [:]
        for cocktail in allCocktails where RecipeSource.libraries.contains(cocktail.source) {
            namesBySource[cocktail.source, default: []].append(cocktail.name)
            if cocktail.isFavourite {
                favouriteNamesBySource[cocktail.source, default: []].insert(cocktail.name)
            }
            context.delete(cocktail)
        }
        try context.save()

        var totalCocktails = 0
        var ingredientsInserted = 0
        for source in RecipeSource.libraries {
            guard let names = namesBySource[source], !names.isEmpty else { continue }
            let result = try importSelectedCocktails(names: names, from: source)
            totalCocktails += result.cocktailsInserted
            ingredientsInserted += result.ingredientsInserted
        }

        if !favouriteNamesBySource.isEmpty {
            let reimported = try context.fetch(FetchDescriptor<Cocktail>())
            for cocktail in reimported {
                if favouriteNamesBySource[cocktail.source]?.contains(cocktail.name) == true {
                    cocktail.isFavourite = true
                }
            }
            try context.save()
        }

        return ImportResult(ingredientsInserted: ingredientsInserted, ingredientsUpdated: ingredientsUpdated, cocktailsInserted: totalCocktails)
    }

    @discardableResult
    func importSharedCocktail(package: SharedCocktailPackage) throws -> ImportResult {
        logger.info("Importing \(package.cocktails.count) shared cocktail(s)")
        return try processImport(cocktailDTOs: package.cocktails, ingredientDTOs: package.ingredients, source: .shared)
    }

    /// Import selected cocktails, pulling in only the ingredients they need that are not already in the store
    @discardableResult
    func importSelectedCocktails(names: [String], from source: RecipeSource) throws -> ImportResult {
        let ingredientDTOs = try BundledLibrary.ingredients()
        let allCocktailDTOs = try BundledLibrary.cocktails(from: source)

        let selectedCocktails = allCocktailDTOs.filter { names.contains($0.name) }
        logger.info("Selected \(selectedCocktails.count)/\(allCocktailDTOs.count) cocktails by name filter")

        return try processImport(cocktailDTOs: selectedCocktails, ingredientDTOs: ingredientDTOs, source: source)
    }

    // MARK: - Core Logic

    @discardableResult
    private func processImport(cocktailDTOs: [CocktailDTO], ingredientDTOs: [IngredientDTO], source: RecipeSource) throws -> ImportResult {
        var existingIngredients = try fetchExistingIngredientsMap()
        logger.info("Store already has \(existingIngredients.count) ingredients")

        // Skip cocktails that already exist for this source (by name) — prevents duplicates on re-import
        let allExisting = (try? context.fetch(FetchDescriptor<Cocktail>())) ?? []
        let existingNamesForSource = Set(allExisting.filter { $0.source == source }.map(\.name))
        let newCocktailDTOs = cocktailDTOs.filter { !existingNamesForSource.contains($0.name) }
        let skippedDuplicates = cocktailDTOs.count - newCocktailDTOs.count
        if skippedDuplicates > 0 {
            logger.info("Skipping \(skippedDuplicates) already-imported cocktails for source '\(source.filePrefix)'")
        }

        let neededIngredientIDs = Set(newCocktailDTOs.flatMap { dto in
            (dto.ingredients + (dto.garnishes ?? [])).map(\.ingredientId)
        })
        logger.info("Need \(neededIngredientIDs.count) ingredient IDs for this import")

        // 1. Insert needed ingredients that do not exist yet
        let ingredientCounts = insertMissingIngredients(
            ingredientDTOs.filter { neededIngredientIDs.contains($0.id) },
            into: &existingIngredients
        )

        // Warn about any ingredient IDs referenced by cocktails but absent from the ingredients file
        let undefinedIDs = neededIngredientIDs.subtracting(ingredientDTOs.map(\.id))
        if !undefinedIDs.isEmpty {
            logger.warning("⚠️ \(undefinedIDs.count) ingredient ID(s) referenced in cocktails but missing from ingredients file: \(undefinedIDs.sorted().joined(separator: ", "))")
        }

        // 2. Insert Cocktails
        var unmappedRefs: [(cocktail: String, ingredientName: String)] = []
        for dto in newCocktailDTOs {
            logger.debug("Processing cocktail: \(dto.name)")
            let recipeIngredients =
                mapRecipeIngredients(dto.ingredients, role: .core, cocktailName: dto.name, existingIngredients: existingIngredients, unmappedRefs: &unmappedRefs)
                + mapRecipeIngredients(dto.garnishes ?? [], role: .garnish, cocktailName: dto.name, existingIngredients: existingIngredients, unmappedRefs: &unmappedRefs)

            let cocktail = Cocktail(
                name: dto.name,
                notes: dto.notes ?? "",
                glass: dto.glass,
                method: dto.method,
                ice: dto.ice,
                source: source,
                imageName: dto.imageName,
                ingredients: recipeIngredients
            )

            for recipeIngredient in recipeIngredients {
                recipeIngredient.cocktail = cocktail
            }

            context.insert(cocktail)
        }

        logger.info("Saving \(newCocktailDTOs.count) cocktails…")
        try context.save()

        let result = ImportResult(
            ingredientsInserted: ingredientCounts.inserted,
            ingredientsSkipped: ingredientCounts.skipped,
            cocktailsInserted: newCocktailDTOs.count,
            unmappedIngredientRefs: unmappedRefs
        )
        logger.info("Import complete:\n\(result.summary)")
        return result
    }

    // MARK: - Helpers

    /// Inserts the ingredients the store doesn't have yet, and adds them to `existing`.
    private func insertMissingIngredients(
        _ dtos: [IngredientDTO],
        into existing: inout [String: Ingredient]
    ) -> (inserted: Int, skipped: Int) {
        var inserted = 0
        var skipped = 0
        for dto in dtos {
            if existing[dto.id] == nil {
                let ingredient = Ingredient(id: dto.id, name: dto.name, type: dto.type)
                context.insert(ingredient)
                existing[dto.id] = ingredient
                inserted += 1
                logger.debug("  + Inserted ingredient: \(dto.id) (\(dto.name))")
            } else {
                skipped += 1
            }
        }
        logger.info("Ingredients — inserted: \(inserted), skipped: \(skipped)")
        return (inserted, skipped)
    }

    private func mapRecipeIngredients(
        _ dtos: [RecipeIngredientDTO],
        role: IngredientRole,
        cocktailName: String,
        existingIngredients: [String: Ingredient],
        unmappedRefs: inout [(cocktail: String, ingredientName: String)]
    ) -> [RecipeIngredient] {
        dtos.enumerated().map { index, dto in
            let recipeIngredient = RecipeIngredient(amount: dto.amount, unit: dto.unit ?? .none, note: dto.note ?? "", role: role, sortOrder: index)
            if let ingredient = existingIngredients[dto.ingredientId] {
                recipeIngredient.ingredient = ingredient
            } else {
                unmappedRefs.append((cocktail: cocktailName, ingredientName: dto.ingredientId))
                logger.warning("  ⚠️ \(cocktailName): no Ingredient found for id '\(dto.ingredientId)'")
            }
            return recipeIngredient
        }
    }

    private func fetchExistingIngredientsMap() throws -> [String: Ingredient] {
        let ingredients = try context.fetch(FetchDescriptor<Ingredient>())
        return Dictionary(uniqueKeysWithValues: ingredients.map { ($0.id, $0) })
    }
}

// MARK: - Bundled Library

/// The ingredient and cocktail lists that ship with the app.
enum BundledLibrary {
    static func ingredients() throws -> [IngredientDTO] {
        try load([IngredientDTO].self, fromFile: "ingredients")
    }

    static func cocktails(from source: RecipeSource) throws -> [CocktailDTO] {
        try load([CocktailDTO].self, fromFile: "\(source.filePrefix)_cocktails")
    }

    /// Ingredient artwork names, which are the bundled ingredients' ids.
    static let ingredientImageNames: [String] = ((try? ingredients()) ?? []).map(\.id).sorted()

    private static func load<T: Decodable>(_ type: T.Type, fromFile name: String) throws -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            logger.error("File not found in bundle: \(name).json")
            throw ImportError.fileNotFound(name)
        }
        let data = try Data(contentsOf: url)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch let decodingError as DecodingError {
            logger.error("Decoding '\(name)' failed: \(detail(of: decodingError))")
            throw ImportError.decodingError(name, decodingError)
        }
    }

    private static func detail(of error: DecodingError) -> String {
        func path(_ context: DecodingError.Context) -> String {
            context.codingPath.map(\.stringValue).joined(separator: ".")
        }
        switch error {
        case .typeMismatch(let type, let context):
            return "Type mismatch — expected \(type) at \(path(context)): \(context.debugDescription)"
        case .valueNotFound(let type, let context):
            return "Missing value — expected \(type) at \(path(context)): \(context.debugDescription)"
        case .keyNotFound(let key, let context):
            return "Missing key '\(key.stringValue)' at \(path(context)): \(context.debugDescription)"
        case .dataCorrupted(let context):
            return "Data corrupted at \(path(context)): \(context.debugDescription)"
        @unknown default:
            return error.localizedDescription
        }
    }
}

private enum ImportError: LocalizedError {
    case fileNotFound(String)
    case decodingError(String, Error)

    var errorDescription: String? {
        switch self {
        case .fileNotFound(let name):
            return "File not found in bundle: \(name).json"
        case .decodingError(let label, let underlying):
            return "Failed to decode '\(label)': \(underlying.localizedDescription)"
        }
    }
}

// MARK: - DTOs

struct IngredientDTO: Codable {
    let id: String
    let name: String
    let type: IngredientType
}

struct RecipeIngredientDTO: Codable {
    let ingredientId: String
    let amount: Double
    let unit: MeasurementUnit?
    let note: String?
}

struct CocktailDTO: Codable {
    let name: String
    let imageName: String?
    let glass: GlassType
    let method: PreparationMethod
    let ice: IceType
    let ingredients: [RecipeIngredientDTO]
    let garnishes: [RecipeIngredientDTO]?
    let notes: String?
}

struct SharedCocktailPackage: Codable {
    let cocktails: [CocktailDTO]
    let ingredients: [IngredientDTO]
}

// MARK: - Import Result

struct ImportResult {
    var ingredientsInserted = 0
    /// Ingredients already in the store and left as they were.
    var ingredientsSkipped = 0
    /// Ingredients already in the store whose name or type was refreshed.
    var ingredientsUpdated = 0
    var cocktailsInserted = 0
    var unmappedIngredientRefs: [(cocktail: String, ingredientName: String)] = []

    var summary: String {
        var lines = [
            "Cocktails inserted: \(cocktailsInserted)",
            "Ingredients inserted: \(ingredientsInserted)",
            "Ingredients already present (skipped): \(ingredientsSkipped)",
            "Ingredients refreshed: \(ingredientsUpdated)"
        ]
        if !unmappedIngredientRefs.isEmpty {
            lines.append("⚠️ Unresolved ingredient refs: \(unmappedIngredientRefs.count)")
            for ref in unmappedIngredientRefs {
                lines.append("  • \(ref.cocktail) → \"\(ref.ingredientName)\"")
            }
        }
        return lines.joined(separator: "\n")
    }
}
