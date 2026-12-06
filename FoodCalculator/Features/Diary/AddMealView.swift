import SwiftData
import SwiftUI

/// Шит «Что съел»: выбрать рецепт и сколько граммов.
struct AddMealView: View {
    let day: Date

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Recipe.name) private var recipes: [Recipe]

    @State private var recipe: Recipe?
    @State private var grams: Double?

    var body: some View {
        NavigationStack {
            Group {
                if recipes.isEmpty {
                    ContentUnavailableView(
                        "Нет рецептов",
                        systemImage: "book.closed",
                        description: Text("Сначала создай рецепт во вкладке «Рецепты».")
                    )
                } else {
                    form
                }
            }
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
        }
    }

    private var form: some View {
        Form {
            Section {
                Picker("Рецепт", selection: $recipe) {
                    Text("Не выбран").tag(nil as Recipe?)
                    ForEach(recipes) { recipe in
                        Text(recipe.name).tag(recipe as Recipe?)
                    }
                }
                .pickerStyle(.navigationLink)
                .onChange(of: recipe) { _, newValue in
                    grams = newValue?.totalGrams
                }
            }

            if let recipe {
                Section {
                    LabeledContent("Съел") {
                        HStack(spacing: 4) {
                            TextField("0", value: $grams, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                            Text("г").foregroundStyle(.secondary)
                        }
                    }
                    Button("Весь рецепт — \(recipe.totalGrams.formattedAmount) г") {
                        grams = recipe.totalGrams
                    }
                    Button("Половину — \((recipe.totalGrams / 2).formattedAmount) г") {
                        grams = recipe.totalGrams / 2
                    }
                } header: {
                    Text("Сколько")
                }

                Section("Итого") {
                    MacroSummaryView(nutrition: recipe.nutrition(grams: grams ?? 0))
                }
            }
        }
    }

    private var canSave: Bool {
        guard let recipe, let grams else { return false }
        return grams > 0 && recipe.totalGrams > 0
    }

    private func save() {
        guard let recipe, let grams else { return }
        context.insert(MealEntry(recipe: recipe, grams: grams, eatenAt: eatenAt))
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
