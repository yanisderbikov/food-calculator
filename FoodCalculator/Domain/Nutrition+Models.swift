import Foundation

extension Product {
    var nutritionPer100g: Nutrition {
        Nutrition(protein: proteinPer100g, fat: fatPer100g, carbs: carbsPer100g, kcal: kcalPer100g)
    }

    func nutrition(grams: Double) -> Nutrition {
        nutritionPer100g.scaled(by: grams / 100)
    }

    /// Поиск по названию; пустой запрос подходит всем.
    func matches(search query: String) -> Bool {
        query.isEmpty || name.localizedStandardContains(query)
    }
}

extension RecipeIngredient {
    var nutrition: Nutrition {
        product?.nutrition(grams: grams) ?? .zero
    }
}

extension Recipe {
    var sortedIngredients: [RecipeIngredient] {
        ingredients.sorted { $0.position < $1.position }
    }

    /// Поиск по названию рецепта и по продуктам в составе; пустой запрос подходит всем.
    func matches(search query: String) -> Bool {
        query.isEmpty
            || name.localizedStandardContains(query)
            || ingredients.contains { $0.product?.name.localizedStandardContains(query) == true }
    }

    /// Вес рецепта = сумма граммов ингредиентов.
    var totalGrams: Double {
        ingredients.reduce(0) { $0 + $1.grams }
    }

    var totalNutrition: Nutrition {
        ingredients.map(\.nutrition).sum
    }

    /// БЖУ порции рецепта весом `grams`.
    func nutrition(grams: Double) -> Nutrition {
        guard totalGrams > 0 else { return .zero }
        return totalNutrition.scaled(by: grams / totalGrams)
    }
}

extension MealEntry {
    /// Запись в дневник со снимком БЖУ рецепта на текущий момент.
    convenience init(recipe: Recipe, grams: Double, eatenAt: Date = .now) {
        let nutrition = recipe.nutrition(grams: grams)
        self.init(
            eatenAt: eatenAt,
            grams: grams,
            recipeName: recipe.name,
            protein: nutrition.protein,
            fat: nutrition.fat,
            carbs: nutrition.carbs,
            kcal: nutrition.kcal,
            recipe: recipe
        )
    }

    var nutrition: Nutrition {
        Nutrition(protein: protein, fat: fat, carbs: carbs, kcal: kcal)
    }
}
