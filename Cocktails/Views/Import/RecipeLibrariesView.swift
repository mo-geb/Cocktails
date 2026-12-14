import SwiftUI
import SwiftData

struct RecipeLibrariesView: View {
    @Environment(\.modelContext) private var modelContext

    /// Number of cocktails in each library, keyed by source id.
    @State private var cocktailCounts: [String: Int] = [:]
    @State private var isImportingIngredients = false
    @State private var isReimportingCocktails = false
    @State private var alert: ImportAlert?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 8) {
                    importAllIngredientsCard
                    reimportEverythingCard
                }

                AdaptiveGrid(.libraries) {
                    ForEach(RecipeSource.libraries) { source in
                        NavigationLink {
                            LibraryCocktailsView(source: source)
                        } label: {
                            LibraryCell(source: source, cocktailCount: cocktailCounts[source.id] ?? 0)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Import")
        .task {
            for source in RecipeSource.libraries {
                let cocktails = (try? BundledLibrary.cocktails(from: source)) ?? []
                cocktailCounts[source.id] = cocktails.count
            }
        }
        .alert(alert?.title ?? Text(verbatim: ""), isPresented: .init(presence: $alert), presenting: alert) { _ in
            Button("OK") {}
        } message: { alert in
            alert.message
        }
    }

    private var importAllIngredientsCard: some View {
        ActionCard(
            systemImage: "leaf.fill",
            color: .green,
            title: Text("Import All Ingredients"),
            subtitle: Text("Add all available ingredients")
        ) {
            guard !isImportingIngredients else { return }
            isImportingIngredients = true
            Task {
                defer { isImportingIngredients = false }
                await Task.yield()
                do {
                    let result = try CocktailImporter(context: modelContext).importIngredients()
                    alert = ImportAlert(
                        title: Text("Ingredients Imported"),
                        message: Text("\(result.ingredientsInserted) added, \(result.ingredientsSkipped) already present.")
                    )
                } catch {
                    alert = ImportAlert(title: Text("Import Failed"), message: Text(error.localizedDescription))
                }
            }
        } trailing: {
            if isImportingIngredients { ProgressView() }
        }
        .disabled(isImportingIngredients)
    }

    private var reimportEverythingCard: some View {
        ActionCard(
            systemImage: "arrow.clockwise",
            color: .blue,
            title: Text("Reimport Everything"),
            subtitle: Text("Refresh ingredients and replace all library cocktails with the latest versions")
        ) {
            guard !isReimportingCocktails else { return }
            isReimportingCocktails = true
            Task {
                defer { isReimportingCocktails = false }
                await Task.yield()
                do {
                    let result = try CocktailImporter(context: modelContext).reimportEverything()
                    alert = ImportAlert(
                        title: Text("Reimport Complete"),
                        message: Text("\(result.cocktailsInserted) cocktails reimported. Ingredients: \(result.ingredientsInserted) added, \(result.ingredientsUpdated) updated.")
                    )
                } catch {
                    alert = ImportAlert(title: Text("Reimport Failed"), message: Text(error.localizedDescription))
                }
            }
        } trailing: {
            if isReimportingCocktails { ProgressView() }
        }
        .disabled(isReimportingCocktails)
    }
}

private struct ImportAlert {
    let title: Text
    let message: Text
}

#Preview {
    NavigationStack {
        RecipeLibrariesView()
    }
}
