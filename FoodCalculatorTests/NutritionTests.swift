import Testing
@testable import FoodCalculator

struct NutritionTests {
    @Test func estimatedKcalUsesAtwaterFactors() {
        #expect(Nutrition.estimatedKcal(protein: 10, fat: 10, carbs: 10) == 170)
    }

    @Test func scalingAndSum() {
        let rice = Nutrition(protein: 7, fat: 0.6, carbs: 79, kcal: 344)
        let half = rice.scaled(by: 0.5)
        #expect(half == Nutrition(protein: 3.5, fat: 0.3, carbs: 39.5, kcal: 172))
        #expect([half, half].sum == rice)
    }
}
