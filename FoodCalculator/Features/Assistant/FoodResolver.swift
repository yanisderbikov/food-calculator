import Foundation

/// Слой поиска продукта: блок из фразы → конкретный продукт с БЖУ, оценкой и уверенностью.
/// Источники по порядку, от самых надёжных:
/// 1. свои рецепты и продукты (с учётом падежей: «овсянки» найдёт «Овсянка»);
/// 2. встроенный справочник (~150 продуктов, нечёткий поиск);
/// 3. Apple Intelligence на устройстве (если есть) — оценка БЖУ;
/// 4. Open Food Facts — поиск по названию в открытой базе (бесплатно, нужна сеть);
/// 5. ничего не нашли — позиция с нулями и пометкой «проверь».
/// Граммы всегда проходят через `PortionSanity`.
@MainActor
struct FoodResolver {
    var products: [Product]
    var recipes: [Recipe]
    var openFoodFacts = OpenFoodFactsClient()

    func resolve(_ item: ParsedFoodItem) async -> FoodCandidate {
        var candidate = await find(item)
        candidate.heardAs = item.name
        return candidate
    }

    private func find(_ item: ParsedFoodItem) async -> FoodCandidate {
        if let recipe = bestMatch(item.name, in: recipes, name: \.name), recipe.totalGrams > 0 {
            let total = recipe.totalGrams
            return FoodCandidate(
                name: recipe.name,
                per100g: recipe.totalNutrition.scaled(by: 100 / total),
                grams: PortionSanity.grams(for: item, pieceGrams: total, maxGrams: max(PortionSanity.maxGrams, total * 3)),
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
                nova: product.nova,
                nutriScore: product.nutriScore,
                ingredientsText: product.ingredientsText,
                additives: product.ingredientsText.map(NovaClassifier.additiveCodes) ?? [],
                source: .myProduct
            )
        }

        let builtIn = GenericFoods.search(item.name).map { match in
            FoodCandidate(
                name: match.food.name,
                per100g: match.food.per100g,
                grams: grams(for: item, pieceGrams: match.food.pieceGrams),
                nova: match.food.nova,
                source: .builtIn,
                confidence: match.confidence
            )
        }
        if let builtIn, builtIn.confidence >= 1 { return builtIn }

        if var estimate = await OnDeviceAI.estimate(food: item.name) {
            estimate.grams = grams(for: item, pieceGrams: estimate.grams)
            estimate.confidence = 0.7
            return estimate
        }

        // Неуверенное совпадение из справочника лучше, чем случайный продукт из сети.
        if let builtIn { return builtIn }

        if var found = try? await openFoodFacts.search(name: item.name) {
            found.grams = grams(for: item, pieceGrams: nil)
            found.confidence = 0.6
            return found
        }

        // Совсем ничего не знаем — оставляем позицию, чтобы пользователь поправил её руками.
        return FoodCandidate(
            name: item.name.capitalizedFirst,
            per100g: .zero,
            grams: grams(for: item, pieceGrams: nil),
            nova: nil,
            source: .aiEstimate,
            confidence: 0
        )
    }

    private func grams(for item: ParsedFoodItem, pieceGrams: Double?) -> Double {
        PortionSanity.grams(for: item, pieceGrams: pieceGrams)
    }

    /// Совпадение по основам слов: каждое слово запроса без окончания должно быть началом
    /// какого-то слова в названии («овсянки» → «овсянк» → «Овсянка на молоке»).
    private func bestMatch<T>(_ query: String, in items: [T], name: KeyPath<T, String>) -> T? {
        let queryStems = Self.stems(query)
        guard !queryStems.isEmpty else { return nil }
        return items
            .map { item -> (item: T, words: [String]) in (item, Self.words(item[keyPath: name])) }
            .filter { candidate in queryStems.allSatisfy { stem in candidate.words.contains { $0.hasPrefix(stem) } } }
            // Из подходящих — с самым коротким названием: «Овсянка» точнее «Овсянка с ягодами».
            .min { $0.words.count < $1.words.count }?
            .item
    }

    nonisolated static func words(_ text: String) -> [String] {
        text.lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
    }

    /// Грубая основа русского слова: срезаем окончание (гласные, «й», «ь»), но не короче 3 букв.
    nonisolated static func stems(_ text: String) -> [String] {
        words(text).filter { $0.count >= 3 }.map { word in
            var stem = word
            while stem.count > 3, let last = stem.last, "аеиоуыэюяйь".contains(last) {
                stem.removeLast()
            }
            return stem
        }
    }
}

extension String {
    var capitalizedFirst: String {
        prefix(1).uppercased() + dropFirst()
    }
}
