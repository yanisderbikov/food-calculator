import Foundation
import SwiftData
import Testing
@testable import FoodCalculator

@MainActor
struct RecipeTests {
    let context: ModelContext

    init() throws {
        context = ModelContext(try Database.makeContainer(inMemory: true))
    }

    private func makeLunch() -> Recipe {
        let rice = Product(name: "Рис", proteinPer100g: 7, fatPer100g: 1, carbsPer100g: 79, kcalPer100g: 344)
        let chicken = Product(name: "Курица", proteinPer100g: 24, fatPer100g: 2, carbsPer100g: 0, kcalPer100g: 113)
        context.insert(rice)
        context.insert(chicken)
        let lunch = Recipe(name: "Обед")
        context.insert(lunch)
        lunch.ingredients = [
            RecipeIngredient(product: rice, grams: 100, position: 0),
            RecipeIngredient(product: chicken, grams: 300, position: 1),
        ]
        return lunch
    }

    @Test func recipeTotals() {
        let lunch = makeLunch()
        #expect(lunch.totalGrams == 400)
        #expect(lunch.totalNutrition == Nutrition(protein: 79, fat: 7, carbs: 79, kcal: 683))
    }

    @Test func portionIsProportionalToWeight() {
        let lunch = makeLunch()
        #expect(lunch.nutrition(grams: 200) == lunch.totalNutrition.scaled(by: 0.5))
    }

    @Test func mealEntryKeepsSnapshotAfterRecipeChanges() throws {
        let lunch = makeLunch()
        let entry = MealEntry(recipe: lunch, grams: 400)
        context.insert(entry)
        try context.save()

        lunch.name = "Обед v2"
        lunch.ingredients.first?.grams = 500

        #expect(entry.recipeName == "Обед")
        #expect(entry.kcal == 683)
    }
}
