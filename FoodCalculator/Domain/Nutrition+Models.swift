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

/// Как запись попала в дневник.
enum InputMethod: String {
    case manual, voice, photo, barcode
}

extension Product {
    var nova: NovaGroup? { novaGroup.flatMap(NovaGroup.init(rawValue:)) }

    var score: FoodScore {
        FoodScore.evaluate(
            nova: nova,
            nutriScore: nutriScore,
            per100g: nutritionPer100g,
            additivesCount: ingredientsText.map(NovaClassifier.additiveCodes)?.count ?? 0
        )
    }

    /// Продукт в справочник из распознанной еды.
    convenience init(candidate: FoodCandidate) {
        self.init(
            name: candidate.displayName,
            proteinPer100g: candidate.per100g.protein,
            fatPer100g: candidate.per100g.fat,
            carbsPer100g: candidate.per100g.carbs,
            kcalPer100g: candidate.per100g.kcal
        )
        barcode = candidate.barcode
        novaGroup = candidate.nova?.rawValue
        nutriScore = candidate.nutriScore
        ingredientsText = candidate.ingredientsText
        source = candidate.source.rawValue
    }
}

extension Recipe {
    /// NOVA блюда — по ингредиенту, дающему больше всего калорий; оценка — средняя по калориям.
    var quality: (nova: NovaGroup?, score: Int?) {
        let parts = ingredients.compactMap { ingredient -> (product: Product, kcal: Double)? in
            ingredient.product.map { ($0, $0.nutrition(grams: ingredient.grams).kcal) }
        }
        var byGroup: [Int: Double] = [:]
        for part in parts {
            if let nova = part.product.novaGroup { byGroup[nova, default: 0] += part.kcal }
        }
        let nova = byGroup.max { $0.value < $1.value }.flatMap { NovaGroup(rawValue: $0.key) }
        let total = parts.reduce(0) { $0 + $1.kcal }
        let score = total > 0
            ? Int((parts.reduce(0) { $0 + Double($1.product.score.value) * $1.kcal } / total).rounded())
            : nil
        return (nova, score)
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
        let quality = recipe.quality
        novaGroup = quality.nova?.rawValue
        score = quality.score
        inputMethod = InputMethod.manual.rawValue
    }

    /// Запись распознанной еды (голос, фото, штрихкод) — без рецепта, со снимком БЖУ и оценки.
    convenience init(candidate: FoodCandidate, method: InputMethod, eatenAt: Date = .now) {
        let nutrition = candidate.nutrition
        self.init(
            eatenAt: eatenAt,
            grams: candidate.grams,
            recipeName: candidate.displayName,
            protein: nutrition.protein,
            fat: nutrition.fat,
            carbs: nutrition.carbs,
            kcal: nutrition.kcal,
            recipe: nil
        )
        novaGroup = candidate.nova?.rawValue
        score = candidate.score.value
        inputMethod = method.rawValue
    }

    var nova: NovaGroup? { novaGroup.flatMap(NovaGroup.init(rawValue:)) }

    var nutrition: Nutrition {
        Nutrition(protein: protein, fat: fat, carbs: carbs, kcal: kcal)
    }
}
