import SwiftData
import SwiftUI

/// Вкладка «Рецепты»: список рецептов и вход в справочник продуктов.
struct RecipesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Recipe.name) private var recipes: [Recipe]

    @State private var editorTarget: RecipeEditorTarget?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        ProductsListView()
                    } label: {
                        Label("Продукты", systemImage: "carrot")
                    }
                }

                Section("Мои рецепты") {
                    if recipes.isEmpty {
                        Text("Нажми «+», чтобы собрать первый рецепт из продуктов.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(recipes) { recipe in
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
            .navigationTitle("Рецепты")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Новый рецепт", systemImage: "plus") { editorTarget = .new }
                }
            }
            .sheet(item: $editorTarget) { target in
                RecipeEditorView(recipe: target.recipe)
            }
        }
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
