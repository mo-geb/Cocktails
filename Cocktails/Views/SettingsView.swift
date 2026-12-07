import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(StoreManager.self) private var store
    @Query private var cocktails: [Cocktail]
    @Query(sort: \Ingredient.name) private var ingredients: [Ingredient]

    @State private var showClearConfirmation = false
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Grid(horizontalSpacing: 12) {
                        GridRow {
                            statCard(icon: "wineglass.fill", color: .purple, value: cocktails.count, title: "Cocktails")
                            statCard(icon: "leaf.fill", color: .green, value: ingredients.count, title: "Ingredients")
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 0, trailing: 0))
                }

                SettingsUpgradeSection(showPaywall: $showPaywall)
                importSection
                dataSection
                SettingsLinksSection()
            }
            .listStyle(.insetGrouped)
            .fullScreenCover(isPresented: $showPaywall) { PaywallView() }
            .restoreOutcomeAlert(store)
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }

    // MARK: - Sections

    private var importSection: some View {
        Section("Libraries") {
            NavigationLink(destination: RecipeLibrariesView()) {
                SettingsLabel(icon: "square.and.arrow.down.fill", color: .mint,
                              title: "Import Library",
                              subtitle: "Browse and add cocktail collections")
            }
        }
    }

    private var dataSection: some View {
        Section {
            Button { showClearConfirmation = true } label: {
                SettingsLabel(icon: "trash.fill", color: .red,
                              title: "Clear Data",
                              subtitle: "Remove cocktails or ingredients")
            }
            .confirmationDialog("Clear Data", isPresented: $showClearConfirmation, titleVisibility: .visible) {
                Button("Clear Unused Ingredients", role: .destructive) { clearUnusedIngredients() }
                Button("Delete Imported Cocktails", role: .destructive) { deleteImportedCocktails() }
                Button("Delete Everything", role: .destructive) { deleteEverything() }
            } message: {
                Text("Choose what to delete. This cannot be undone.")
            }
        } header: {
            Text("Data")
        }
    }

    // MARK: - Row helpers

    private func statCard(icon: String, color: Color, value: Int, title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Spacer()
            }

            VStack(alignment: .leading, spacing: 0) {
                Text("\(value)")
                    .font(.title.bold())
                    .monospacedDigit()
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .cardBackground(cornerRadius: 18)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Data actions

    private func clearUnusedIngredients() {
        for ingredient in ingredients where ingredient.usages?.isEmpty ?? true {
            modelContext.delete(ingredient)
        }
        try? modelContext.save()
    }

    private func deleteImportedCocktails() {
        for cocktail in cocktails where cocktail.source != .custom {
            modelContext.delete(cocktail)
        }
        try? modelContext.save()
    }

    private func deleteEverything() {
        cocktails.forEach { modelContext.delete($0) }
        ingredients.forEach { modelContext.delete($0) }
        try? modelContext.save()
    }
}

// MARK: - Sections

/// Reads the store, so it's its own view: a restore in progress updates only
/// this section rather than the whole Settings list.
private struct SettingsUpgradeSection: View {
    @Environment(StoreManager.self) private var store
    @Binding var showPaywall: Bool

    var body: some View {
        Section("Unlimited") {
            if store.isUnlimited {
                HStack {
                    SettingsLabel(icon: "infinity", color: .green,
                                  title: "Unlimited Cocktails",
                                  subtitle: "Thanks for your support")
                    Spacer()
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                }
            } else {
                Button { showPaywall = true } label: {
                    SettingsLabel(icon: "infinity", color: .purple,
                                  title: "Unlimited Cocktails",
                                  subtitle: "Unlock more than \(StoreManager.freeCocktailLimit) cocktails")
                }

                Button {
                    Task { await store.restore() }
                } label: {
                    HStack {
                        SettingsLabel(icon: "arrow.clockwise", color: .gray,
                                      title: "Restore Purchases",
                                      subtitle: "Already bought? Restore here")
                        if store.restoreInFlight {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(store.restoreInFlight)
            }
        }
    }
}

/// The link tiles. The bottom row's tiles match the top row's width, which is
/// measured here so resizing the window only updates this section.
private struct SettingsLinksSection: View {
    @State private var linkButtonWidth: CGFloat = 100

    var body: some View {
        Section {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    linkButton(url: Links.website, icon: "globe", title: "Website")
                    linkButton(url: Links.terms, icon: "doc.text", title: "Terms")
                    linkButton(url: Links.privacy, icon: "hand.raised", title: "Privacy")
                }
                .onGeometryChange(for: CGFloat.self) { proxy in
                    (proxy.size.width - 24) / 3
                } action: { width in
                    linkButtonWidth = width
                }

                HStack(spacing: 12) {
                    linkButton(url: Links.guide, icon: "book", title: "Guide")
                        .frame(width: linkButtonWidth)
                    linkButton(url: Links.support, icon: "envelope", title: "Support")
                        .frame(width: linkButtonWidth)
                }
                .frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 8, trailing: 20))
        } header: {
            Text("More")
        } footer: {
            Text("v\(Bundle.main.appVersion) (Build \(Bundle.main.buildNumber))", comment: "Settings footer: app version and build number")
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 8)
        }
    }

    private func linkButton(url: URL, icon: String, title: LocalizedStringKey) -> some View {
        Link(destination: url) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title3)
                Text(title)
                    .font(.caption)
            }
            .foregroundStyle(.tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .cardBackground(cornerRadius: 18)
        }
    }

    private enum Links {
        static let website    = URL(string: "https://mo-geb.com/apps/cocktails")!
        static let terms      = URL(string: "https://mo-geb.com/apps/cocktails/terms")!
        static let privacy    = URL(string: "https://mo-geb.com/apps/cocktails/privacy")!
        static let guide      = URL(string: "https://mo-geb.com/apps/cocktails/guide")!
        static let support    = URL(string: "mailto:support@mo-geb.com")!
    }
}

private struct SettingsLabel: View {
    let icon: String
    let color: Color
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey

    var body: some View {
        HStack(spacing: 12) {
            IconTile(systemImage: icon, color: color, size: 30, textStyle: .subheadline, weight: .semibold)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .foregroundStyle(Color.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
        }
    }
}

#if DEBUG
#Preview("Unlimited", traits: .sampleData) {
    SettingsView()
        .environment(StoreManager(isUnlimited: true))
}

#Preview("Free", traits: .sampleData) {
    SettingsView()
        .environment(StoreManager(isUnlimited: false))
}
#endif
