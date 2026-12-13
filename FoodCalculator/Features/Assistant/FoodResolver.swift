import Foundation

/// Название из фразы → конкретный продукт с БЖУ и оценкой.
/// Порядок: свои рецепты → свои продукты → встроенный справочник → оценка Apple Intelligence.
@MainActor
struct FoodResolver {
    var products: [Product]
    var recipes: [Recipe]

    func resolve(_ item: ParsedFoodItem) async -> FoodCandidate {
        if let recipe = bestMatch(item.name, in: recipes, name: \.name), recipe.totalGrams > 0 {
            let total = recipe.totalGrams
            let grams = PortionSanity.grams(for: item, pieceGrams: total, maxGrams: max(PortionSanity.maxGrams, total * 3))
            return FoodCandidate(
                name: recipe.name,
                per100g: recipe.totalNutrition.scaled(by: 100 / total),
                grams: grams,
                nova: recipe.quality.nova,
                source: .myRecipe,
                recipeName: recipe.name
            )
        }

        if let product = bestMatch(item.name, in: products, name: \.name) {
            return FoodCandidate(
                name: product.name,
                barcode: product.barcode,
                per100g: product.nutritionPer100g,
                grams: grams(for: item, pieceGrams: nil),
                nova: product.novaGroup.flatMap(NovaGroup.init(rawValue:)),
                nutriScore: product.nutriScore,
                ingredientsText: product.ingredientsText,
                additives: product.ingredientsText.map(NovaClassifier.additiveCodes) ?? [],
                source: .myProduct
            )
        }

        if let generic = GenericFoods.match(item.name) {
            return FoodCandidate(
                name: generic.name,
                per100g: generic.per100g,
                grams: grams(for: item, pieceGrams: generic.pieceGrams),
                nova: generic.nova,
                source: .builtIn
            )
        }

        if var estimate = await OnDeviceAI.estimate(food: item.name) {
            estimate.grams = grams(for: item, pieceGrams: estimate.grams)
            return estimate
        }

        // Совсем ничего не знаем — оставляем позицию, чтобы пользователь поправил её руками.
        return FoodCandidate(
            name: item.name.capitalizedFirst,
            per100g: .zero,
            grams: grams(for: item, pieceGrams: nil),
            nova: nil,
            source: .aiEstimate
        )
    }

    private func grams(for item: ParsedFoodItem, pieceGrams: Double?) -> Double {
        PortionSanity.grams(for: item, pieceGrams: pieceGrams)
    }

    /// Полное совпадение, потом «название содержит запрос», потом наоборот.
    private func bestMatch<T>(_ query: String, in items: [T], name: KeyPath<T, String>) -> T? {
        let q = query.lowercased().replacingOccurrences(of: "ё", with: "е")
        guard q.count >= 3 else { return nil }
        func n(_ item: T) -> String { item[keyPath: name].lowercased().replacingOccurrences(of: "ё", with: "е") }
        return items.first { n($0) == q }
            ?? items.first { n($0).hasPrefix(q) }
            ?? items.first { q.hasPrefix(n($0)) && n($0).count >= 4 }
    }
}

extension String {
    var capitalizedFirst: String {
        prefix(1).uppercased() + dropFirst()
    }
}
