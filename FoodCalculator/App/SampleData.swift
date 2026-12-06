#if DEBUG
import Foundation
import SwiftData

/// Демо-данные для превью и скриншотов (запуск с аргументом `-seedSampleData`).
@MainActor
enum SampleData {
    static var previewContainer: ModelContainer {
        let container = try! Database.makeContainer(inMemory: true)
        seedIfEmpty(container.mainContext)
        return container
    }

    static func seedIfEmpty(_ context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<Product>())) ?? 0
        guard existing == 0 else { return }

        let rice = Product(name: "Рис", proteinPer100g: 7, fatPer100g: 0.6, carbsPer100g: 79, kcalPer100g: 344)
        let chicken = Product(name: "Куриное филе", proteinPer100g: 23.6, fatPer100g: 1.9, carbsPer100g: 0.4, kcalPer100g: 113)
        let oats = Product(name: "Овсянка", proteinPer100g: 12.3, fatPer100g: 6.1, carbsPer100g: 59.5, kcalPer100g: 342)
        let milk = Product(name: "Молоко 2,5%", proteinPer100g: 2.8, fatPer100g: 2.5, carbsPer100g: 4.7, kcalPer100g: 52)
        let banana = Product(name: "Банан", proteinPer100g: 1.5, fatPer100g: 0.2, carbsPer100g: 21.8, kcalPer100g: 95)
        [rice, chicken, oats, milk, banana].forEach(context.insert)

        let lunch = Recipe(name: "Обед: рис с курицей")
        context.insert(lunch)
        lunch.ingredients = [
            RecipeIngredient(product: rice, grams: 100, position: 0),
            RecipeIngredient(product: chicken, grams: 300, position: 1),
        ]

        let breakfast = Recipe(name: "Овсянка с бананом")
        context.insert(breakfast)
        breakfast.ingredients = [
            RecipeIngredient(product: oats, grams: 60, position: 0),
            RecipeIngredient(product: milk, grams: 200, position: 1),
            RecipeIngredient(product: banana, grams: 120, position: 2),
        ]

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        context.insert(MealEntry(recipe: breakfast, grams: 380, eatenAt: today.addingTimeInterval(9 * 3600)))
        context.insert(MealEntry(recipe: lunch, grams: 250, eatenAt: today.addingTimeInterval(14 * 3600)))

        // Прошлые дни — чтобы было что показать на вкладке «Прогресс».
        let history: [(daysAgo: Int, breakfast: Double, lunch: Double)] = [
            (1, 380, 800), (2, 570, 600), (3, 190, 400), (4, 380, 700), (5, 380, 400), (6, 570, 800),
        ]
        for item in history {
            let day = calendar.date(byAdding: .day, value: -item.daysAgo, to: today)!
            context.insert(MealEntry(recipe: breakfast, grams: item.breakfast, eatenAt: day.addingTimeInterval(9 * 3600)))
            context.insert(MealEntry(recipe: lunch, grams: item.lunch, eatenAt: day.addingTimeInterval(14 * 3600)))
        }

        let weekAgo = calendar.date(byAdding: .day, value: -6, to: today)!
        context.insert(NutritionGoal(effectiveFrom: weekAgo, kcal: 2000, protein: 120, fat: 60, carbs: 220))
        try? context.save()
    }
}
#endif
