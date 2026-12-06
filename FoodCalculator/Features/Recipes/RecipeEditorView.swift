import SwiftData
import SwiftUI

/// Создание и редактирование рецепта. Работает с черновиком,
/// в БД пишет только по «Сохранить» — «Отмена» ничего не меняет.
struct RecipeEditorView: View {
    let recipe: Recipe?
    var onSave: (Recipe) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var items: [DraftIngredient]
    @State private var isPickingProduct = false

    init(recipe: Recipe?, onSave: @escaping (Recipe) -> Void = { _ in }) {
        self.recipe = recipe
        self.onSave = onSave
        _name = State(initialValue: recipe?.name ?? "")
        _items = State(initialValue: recipe?.sortedIngredients.compactMap(DraftIngredient.init) ?? [])
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название, например «Обед»", text: $name)
                }

                Section {
                    ForEach($items) { $item in
                        IngredientRow(item: $item)
                    }
                    .onDelete { items.remove(atOffsets: $0) }
                    .onMove { items.move(fromOffsets: $0, toOffset: $1) }

                    Button("Добавить продукт", systemImage: "plus.circle.fill") {
                        isPickingProduct = true
                    }
                } header: {
                    Text("Ингредиенты")
                } footer: {
                    Text("Нет нужного продукта? Создай его прямо из поиска — понадобится БЖУ на 100 г.")
                }

                if !items.isEmpty {
                    Section("Итого · \(totalGrams.formattedAmount) г") {
                        MacroSummaryView(nutrition: totalNutrition)
                    }
                }
            }
            .navigationTitle(recipe == nil ? "Новый рецепт" : "Рецепт")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save)
                        .disabled(!canSave)
                }
            }
            .sheet(isPresented: $isPickingProduct) {
                ProductPickerView { product in
                    items.append(DraftIngredient(product: product, grams: 100))
                }
            }
        }
    }

    private var totalGrams: Double {
        items.reduce(0) { $0 + $1.grams }
    }

    private var totalNutrition: Nutrition {
        items.map { $0.product.nutrition(grams: $0.grams) }.sum
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && !items.isEmpty && items.allSatisfy { $0.grams > 0 }
    }

    private func save() {
        let target: Recipe
        if let recipe {
            target = recipe
            target.ingredients.forEach(context.delete)
            target.ingredients = []
        } else {
            target = Recipe(name: trimmedName)
            context.insert(target)
        }
        target.name = trimmedName
        target.ingredients = items.enumerated().map { index, item in
            RecipeIngredient(product: item.product, grams: item.grams, position: index)
        }
        onSave(target)
        dismiss()
    }
}

struct DraftIngredient: Identifiable {
    let id = UUID()
    var product: Product
    var grams: Double

    init(product: Product, grams: Double) {
        self.product = product
        self.grams = grams
    }

    init?(_ ingredient: RecipeIngredient) {
        guard let product = ingredient.product else { return nil }
        self.init(product: product, grams: ingredient.grams)
    }
}

private struct IngredientRow: View {
    @Binding var item: DraftIngredient

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.product.name)
                Text(item.product.nutrition(grams: item.grams).macrosLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer()
            TextField("0", value: $item.grams, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 70)
                .monospacedDigit()
            Text("г").foregroundStyle(.secondary)
        }
    }
}

#if DEBUG
#Preview {
    RecipeEditorView(recipe: nil)
        .modelContainer(SampleData.previewContainer)
}
#endif
