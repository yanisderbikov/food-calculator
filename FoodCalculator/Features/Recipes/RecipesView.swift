import SwiftData
import SwiftUI

/// Вкладка «Рецепты»: список рецептов и вход в справочник продуктов.
struct RecipesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Recipe.name) private var recipes: [Recipe]

    @State private var editorTarget: RecipeEditorTarget?
    @State private var isCreatingProduct = false
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                if trimmedSearch.isEmpty {
                    Section {
                        NavigationLink {
                            ProductsListView()
                        } label: {
                            Label("Продукты", systemImage: "carrot")
                        }
                    }
                }

                Section("Мои рецепты") {
                    if recipes.isEmpty {
                        Text("Нажми «+», чтобы собрать первый рецепт из продуктов.")
                            .foregroundStyle(.secondary)
                    } else if filtered.isEmpty {
                        Text("Ничего не нашлось по «\(trimmedSearch)».")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(filtered) { recipe in
                            Button {
                                editorTarget = .existing(recipe)
                            } label: {
                                RecipeRow(recipe: recipe)
                            }
                            .tint(.primary)
                            .swipeActions {
                                DeleteSwipeButton { context.delete(recipe) }
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Рецепт или продукт в составе")
            .navigationTitle("Рецепты")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu("Создать", systemImage: "plus") {
                        Button("Новый рецепт", systemImage: "book.closed") { editorTarget = .new }
                        Button("Новый продукт", systemImage: "carrot") { isCreatingProduct = true }
                    }
                }
            }
            .sheet(item: $editorTarget) { target in
                RecipeEditorView(recipe: target.recipe)
            }
            .sheet(isPresented: $isCreatingProduct) {
                ProductFormView(product: nil)
            }
        }
    }

    private var trimmedSearch: String {
        search.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filtered: [Recipe] {
        recipes.filter { $0.matches(search: trimmedSearch) }
    }
}

enum RecipeEditorTarget: Identifiable {
    case new
    case existing(Recipe)

    var id: String {
        switch self {
        case .new: "new"
        case .existing(let recipe): "\(recipe.persistentModelID.hashValue)"
        }
    }

    var recipe: Recipe? {
        if case .existing(let recipe) = self { recipe } else { nil }
    }
}

private struct RecipeRow: View {
    let recipe: Recipe

    var body: some View {
        let total = recipe.totalNutrition
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(recipe.name)
                    .font(.headline)
                Spacer()
                Text("\(total.kcal.formattedKcal) ккал")
                    .monospacedDigit()
            }
            HStack {
                Text("\(recipe.totalGrams.formattedAmount) г")
                Spacer()
                Text(total.macrosLine)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
        .contentShape(Rectangle())
    }
}

#if DEBUG
#Preview {
    RecipesView()
        .modelContainer(SampleData.previewContainer)
}
#endif
