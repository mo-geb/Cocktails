import SwiftUI
import SwiftData

struct LibraryCounts {
    var cocktails: Int = 0
}

struct RecipeLibrariesView: View {
    @Environment(\.modelContext) private var modelContext

    private let sources = RecipeSource.allCases.filter { !$0.filePrefix.isEmpty }
    @State private var counts: [String: LibraryCounts] = [:]
    @State private var isImportingIngredients = false
    @State private var isReimportingCocktails = false
    @State private var alert: AlertItem?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 8) {
                    importAllIngredientsCard
                    reimportEverythingCard
                }

                AdaptiveGrid(.libraries) {
                    ForEach(sources) { source in
                        NavigationLink {
                            LibraryCocktailsView(source: source)
                        } label: {
                            LibraryCell(source: source, counts: counts[source.id] ?? LibraryCounts())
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
            for source in sources {
                counts[source.id] = loadCounts(for: source)
            }
        }
        .alert(alert?.title ?? Text(verbatim: ""), isPresented: .init(presence: $alert), presenting: alert) { _ in
            Button("OK") {}
        } message: { item in
            item.message
        }
    }

    private var importAllIngredientsCard: some View {
        importActionCard(
            icon: "leaf.fill", color: .green,
            title: "Import All Ingredients",
            subtitle: "Add all available ingredients",
            isLoading: isImportingIngredients
        ) {
            guard !isImportingIngredients else { return }
            isImportingIngredients = true
            Task { @MainActor in
                defer { isImportingIngredients = false }
                await Task.yield()
                do {
                    let result = try CocktailImporter(context: modelContext).importIngredients()
                    alert = .ingredientsSuccess(result)
                } catch {
                    alert = .ingredientsFailure(error.localizedDescription)
                }
            }
        }
    }

    private var reimportEverythingCard: some View {
        importActionCard(
            icon: "arrow.clockwise", color: .blue,
            title: "Reimport Everything",
            subtitle: "Refresh ingredients and replace all library cocktails with the latest versions",
            isLoading: isReimportingCocktails
        ) {
            guard !isReimportingCocktails else { return }
            isReimportingCocktails = true
            Task { @MainActor in
                defer { isReimportingCocktails = false }
                await Task.yield()
                do {
                    let result = try CocktailImporter(context: modelContext).reimportEverything()
                    alert = .cocktailsSuccess(result)
                } catch {
                    alert = .cocktailsFailure(error.localizedDescription)
                }
            }
        }
    }

    private func importActionCard(
        icon: String,
        color: Color,
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        isLoading: Bool,
        action: @escaping () -> Void
    ) -> some View {
        ActionCard(systemImage: icon, color: color, title: Text(title), subtitle: Text(subtitle), action: action) {
            if isLoading { ProgressView() }
        }
        .disabled(isLoading)
    }

    private func loadCounts(for source: RecipeSource) -> LibraryCounts {
        var result = LibraryCounts()
        let prefix = source.filePrefix
        if let url = Bundle.main.url(forResource: "\(prefix)_cocktails", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            result.cocktails = arr.count
        }
        return result
    }
}

private enum AlertItem {
    case ingredientsSuccess(ImportResult)
    case ingredientsFailure(String)
    case cocktailsSuccess(ImportResult)
    case cocktailsFailure(String)

    var title: Text {
        switch self {
        case .ingredientsSuccess: Text("Ingredients Imported")
        case .ingredientsFailure: Text("Import Failed")
        case .cocktailsSuccess: Text("Reimport Complete")
        case .cocktailsFailure: Text("Reimport Failed")
        }
    }

    var message: Text {
        switch self {
        case .ingredientsSuccess(let r):
            Text("\(r.ingredientsInserted) added, \(r.ingredientsSkipped) already present.")
        case .cocktailsSuccess(let r):
            Text("\(r.cocktailsInserted) cocktails reimported. Ingredients: \(r.ingredientsInserted) added, \(r.ingredientsSkipped) updated.")
        case .ingredientsFailure(let e), .cocktailsFailure(let e):
            Text(e)
        }
    }
}

#Preview {
    NavigationStack {
        RecipeLibrariesView()
    }
}
