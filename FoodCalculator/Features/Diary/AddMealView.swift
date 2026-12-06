import SwiftData
import SwiftUI

/// Шит «Что съел»: выбрать рецепт и сколько — в порциях (по умолчанию) или в граммах.
/// 1 порция = весь рецепт. Отсюда же можно создать новый рецепт или продукт.
struct AddMealView: View {
    let day: Date

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Recipe.name) private var recipes: [Recipe]

    @State private var recipe: Recipe?
    @State private var unit: AmountUnit = .portions
    @State private var portions: Double = 1
    @State private var grams: Double?
    @State private var isCreatingRecipe = false
    @State private var isCreatingProduct = false
    @State private var search = ""
    @State private var isSearchPresented = false

    enum AmountUnit: String, CaseIterable, Identifiable {
        case portions = "Порции"
        case grams = "Граммы"
        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            Group {
                if recipes.isEmpty {
                    ContentUnavailableView {
                        Label("Нет рецептов", systemImage: "book.closed")
                    } description: {
                        Text("Собери рецепт из продуктов — и сразу запиши, сколько съел.")
                    } actions: {
                        Button("Создать рецепт") { isCreatingRecipe = true }
                            .buttonStyle(.borderedProminent)
                        Button("Создать продукт") { isCreatingProduct = true }
                    }
                } else {
                    form
                }
            }
            .searchable(
                text: $search,
                isPresented: $isSearchPresented,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Рецепт или продукт в составе"
            )
            .navigationTitle("Что съел")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Добавить", action: save)
                        .disabled(!canSave)
                }
            }
            .sheet(isPresented: $isCreatingRecipe) {
                // Новый рецепт сразу выбирается для записи.
                RecipeEditorView(recipe: nil) { recipe = $0 }
            }
            .sheet(isPresented: $isCreatingProduct) {
                ProductFormView(product: nil)
            }
        }
    }

    private var form: some View {
        Form {
            if let recipe {
                amountSection(recipe)

                Section("Итого · \(eatenGrams(recipe).formattedAmount) г") {
                    MacroSummaryView(nutrition: recipe.nutrition(grams: eatenGrams(recipe)))
                }
            }

            Section("Рецепт") {
                if !recipes.contains(where: { $0.matches(search: trimmedSearch) }) {
                    Text("Ничего не нашлось по «\(trimmedSearch)».")
                        .foregroundStyle(.secondary)
                }
                Picker("Рецепт", selection: $recipe) {
                    ForEach(filteredRecipes) { recipe in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(recipe.name)
                            Text("1 порция · \(recipe.totalGrams.formattedAmount) г · \(recipe.totalNutrition.kcal.formattedKcal) ккал")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .tag(recipe as Recipe?)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .onChange(of: recipe) {
                    // Выбрали рецепт из результатов — закрываем поиск, чтобы были видны количество и итог.
                    isSearchPresented = false
                    search = ""
                }
            }

            Section {
                Button("Новый рецепт", systemImage: "book.closed") { isCreatingRecipe = true }
                Button("Новый продукт", systemImage: "carrot") { isCreatingProduct = true }
            }
        }
        .animation(.default, value: recipe)
        .animation(.default, value: unit)
    }

    private func amountSection(_ recipe: Recipe) -> some View {
        Section {
            Picker("Единицы", selection: $unit) {
                ForEach(AmountUnit.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .onChange(of: unit) { _, newValue in
                // При переключении сохраняем то же количество еды.
                switch newValue {
                case .grams: grams = (portions * recipe.totalGrams).rounded()
                case .portions:
                    if let grams, recipe.totalGrams > 0 {
                        portions = MealAmount.portionPresets.min {
                            abs($0 - grams / recipe.totalGrams) < abs($1 - grams / recipe.totalGrams)
                        } ?? 1
                    }
                }
            }

            switch unit {
            case .portions:
                Picker("Порции", selection: $portions) {
                    ForEach(MealAmount.portionPresets, id: \.self) { value in
                        Text(MealAmount.portionLabel(value)).tag(value)
                    }
                }
                .pickerStyle(.segmented)
            case .grams:
                LabeledContent("Съел") {
                    HStack(spacing: 4) {
                        TextField("0", value: $grams, format: .number)
                            .accessibilityIdentifier("gramsField")
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                        Text("г").foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Сколько")
        } footer: {
            Text("1 порция — весь рецепт (\(recipe.totalGrams.formattedAmount) г).")
        }
    }

    private var trimmedSearch: String {
        search.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Выбранный рецепт остаётся в списке, даже если не подходит под запрос, — у пикера всегда есть его тег.
    private var filteredRecipes: [Recipe] {
        recipes.filter { $0 == recipe || $0.matches(search: trimmedSearch) }
    }

    private var amount: MealAmount {
        switch unit {
        case .portions: .portions(portions)
        case .grams: .grams(grams ?? 0)
        }
    }

    private func eatenGrams(_ recipe: Recipe) -> Double {
        amount.grams(recipeWeight: recipe.totalGrams)
    }

    private var canSave: Bool {
        guard let recipe else { return false }
        return recipe.totalGrams > 0 && eatenGrams(recipe) > 0
    }

    private func save() {
        guard let recipe else { return }
        context.insert(MealEntry(recipe: recipe, grams: eatenGrams(recipe), eatenAt: eatenAt))
        dismiss()
    }

    /// Выбранный день + текущее время (чтобы можно было записать за прошлый день).
    private var eatenAt: Date {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return .now }
        let time = calendar.dateComponents([.hour, .minute], from: .now)
        return calendar.date(
            bySettingHour: time.hour ?? 12, minute: time.minute ?? 0, second: 0, of: day
        ) ?? day
    }
}

#if DEBUG
#Preview {
    AddMealView(day: .now)
        .modelContainer(SampleData.previewContainer)
}
#endif
