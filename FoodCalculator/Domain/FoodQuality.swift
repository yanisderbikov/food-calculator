import Foundation

/// Степень обработки продукта по классификации NOVA (Monteiro et al., её же использует Open Food Facts).
enum NovaGroup: Int, CaseIterable, Identifiable, Codable {
    /// Необработанные или минимально обработанные: овощи, фрукты, крупы, мясо, молоко, яйца.
    case unprocessed = 1
    /// Кулинарные ингредиенты: масло, сахар, соль, мука.
    case culinaryIngredient = 2
    /// Обработанные: сыр, консервы, свежий хлеб, копчёности — продукт + соль/сахар/масло.
    case processed = 3
    /// Ультраобработанные: промышленные сладости, колбаса, газировка, фастфуд — с добавками,
    /// которых нет на домашней кухне.
    case ultraProcessed = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .unprocessed: "Натуральный"
        case .culinaryIngredient: "Кулинарный ингредиент"
        case .processed: "Обработанный"
        case .ultraProcessed: "Ультраобработанный"
        }
    }

    var shortTitle: String { "NOVA \(rawValue)" }

    var explanation: String {
        switch self {
        case .unprocessed: "Необработанный или минимально обработанный продукт."
        case .culinaryIngredient: "Ингредиент для готовки: масло, сахар, соль, мука."
        case .processed: "Продукт с добавлением соли, сахара или масла, консервирование, копчение."
        case .ultraProcessed: "Промышленный продукт с добавками, которых нет на домашней кухне."
        }
    }
}

/// Итоговая оценка продукта 0…100 и понятные причины, из чего она сложилась.
struct FoodScore: Equatable {
    var value: Int
    var reasons: [String]

    enum Grade: String {
        case excellent, good, mediocre, poor

        var title: String {
            switch self {
            case .excellent: "Отлично"
            case .good: "Хорошо"
            case .mediocre: "Так себе"
            case .poor: "Плохо"
            }
        }
    }

    var grade: Grade {
        switch value {
        case 75...: .excellent
        case 50..<75: .good
        case 25..<50: .mediocre
        default: .poor
        }
    }

    /// Оценка складывается из степени обработки (главное), Nutri-Score и состава БЖУ на 100 г.
    /// Если степень обработки неизвестна, считаем её средней (NOVA 3) и говорим об этом.
    static func evaluate(
        nova: NovaGroup?,
        nutriScore: String? = nil,
        per100g: Nutrition,
        additivesCount: Int = 0
    ) -> FoodScore {
        var reasons: [String] = []
        var score: Double

        switch nova {
        case .unprocessed?: score = 90; reasons.append("необработанный продукт")
        case .culinaryIngredient?: score = 65; reasons.append("кулинарный ингредиент")
        case .processed?: score = 60; reasons.append("обработанный продукт")
        case .ultraProcessed?: score = 30; reasons.append("ультраобработанный продукт")
        case nil: score = 60; reasons.append("степень обработки неизвестна")
        }

        if let grade = nutriScore?.lowercased().first {
            let delta: Double = switch grade {
            case "a": 10
            case "b": 5
            case "c": 0
            case "d": -10
            case "e": -20
            default: 0
            }
            score += delta
            reasons.append("Nutri-Score \(String(grade).uppercased())")
        } else if per100g.kcal > 0 {
            // Без Nutri-Score смотрим на плотность белка: сколько белка на 100 ккал.
            let proteinPer100kcal = per100g.protein / per100g.kcal * 100
            if proteinPer100kcal >= 8 {
                score += 5; reasons.append("много белка")
            }
            if per100g.kcal >= 450 && per100g.protein < 10 {
                score -= 10; reasons.append("очень калорийный")
            }
        }

        if additivesCount >= 5 {
            score -= 10; reasons.append("\(additivesCount) пищевых добавок")
        } else if additivesCount > 0 {
            score -= Double(additivesCount) * 2; reasons.append("добавки: \(additivesCount)")
        }

        return FoodScore(value: Int(min(100, max(0, score)).rounded()), reasons: reasons)
    }
}

/// Определяет группу NOVA по тексту состава — упрощённый перенос правил Open Food Facts
/// (openfoodfacts-server, `Food.pm` / `nova_groups`): ищем «маркеры» ультраобработки
/// (добавки определённых классов и промышленные ингредиенты) и маркеры обработки.
enum NovaClassifier {
    /// Ингредиенты, которых не бывает на домашней кухне (маркеры NOVA 4).
    static let ultraProcessingMarkers: [String] = [
        // ru
        "ароматизатор", "усилитель вкуса", "глутамат", "краситель", "эмульгатор", "подсластитель",
        "мальтодекстрин", "декстроз", "глюкозный сироп", "глюкозно-фруктозный", "фруктозный сироп",
        "инвертный сироп", "инвертированный сахар", "кукурузный сироп", "гидрогенизир", "переэтерифицир",
        "модифицированный крахмал", "крахмал модифицир", "изолят", "гидролизат", "казеинат",
        "сывороточный белок", "соевый белок", "растительный жир", "заменитель молочного жира",
        "стабилизатор", "загуститель", "пеногаситель", "глазирователь",
        "лецитин", "карагинан", "ксантан", "камедь", "пальмовое масло", "фосфат", "нитрит",
        "аспартам", "сукралоз", "ацесульфам", "цикламат", "сахарин", "стевиол",
        // en
        "flavour", "flavor", "flavoring", "flavouring", "flavor enhancer", "colour", "color",
        "emulsifier", "sweetener", "maltodextrin", "dextrose", "glucose syrup", "glucose-fructose",
        "fructose syrup", "corn syrup", "invert sugar", "hydrogenated", "interesterified",
        "modified starch", "protein isolate", "hydrolysed", "hydrolyzed", "caseinate", "whey protein",
        "thickener", "stabiliser", "stabilizer", "glazing agent", "carrageenan", "xanthan",
        "aspartame", "sucralose", "acesulfame",
    ]

    /// Ингредиенты, которые делают продукт как минимум «обработанным» (NOVA 3).
    static let processingMarkers: [String] = [
        "сахар", "соль", "масло", "уксус", "мёд", "мед ", "консервант", "дрожж", "сироп",
        "sugar", "salt", "oil", "vinegar", "honey", "preservative", "yeast", "syrup",
    ]

    /// Классы E-добавок, которые OFF считает маркерами ультраобработки:
    /// красители E1xx, усилители вкуса E6xx, подсластители E95x/E96x, эмульгаторы/загустители
    /// E4xx (кроме нескольких простых), глазирователи E9xx.
    static func isUltraProcessingAdditive(_ number: Int) -> Bool {
        switch number {
        case 100...199: true            // красители
        case 400...499: ![406, 440].contains(number) // эмульгаторы, загустители (агар и пектин — нет)
        case 620...650: true            // усилители вкуса
        case 900...999: true            // глазирователи, подсластители, газы
        case 1400...1452: true          // модифицированные крахмалы
        default: false
        }
    }

    struct Result: Equatable {
        var group: NovaGroup
        var markers: [String]
        var additives: [String]
    }

    /// `nil`, если текста состава нет.
    static func classify(ingredients text: String) -> Result? {
        let normalized = text.lowercased()
            .replacingOccurrences(of: "ё", with: "е")
        let trimmed = normalized.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let additives = additiveCodes(in: normalized)
        var markers = ultraProcessingMarkers.filter { normalized.contains($0) }
        markers += additives.filter { code in
            Int(code.dropFirst().prefix { $0.isNumber }).map(isUltraProcessingAdditive) ?? false
        }

        if !markers.isEmpty {
            return Result(group: .ultraProcessed, markers: markers, additives: additives)
        }

        let ingredientCount = trimmed.split(whereSeparator: { ",;".contains($0) }).count
        let processing = processingMarkers.filter { normalized.contains($0) }
        if !processing.isEmpty || !additives.isEmpty {
            // Один ингредиент «сахар» / «масло» — это кулинарный ингредиент, а не обработанный продукт.
            if ingredientCount <= 1 {
                return Result(group: .culinaryIngredient, markers: processing, additives: additives)
            }
            return Result(group: .processed, markers: processing, additives: additives)
        }
        return Result(group: .unprocessed, markers: [], additives: [])
    }

    /// Коды добавок вида E330, Е 471, e-150d (русская «Е» тоже).
    static func additiveCodes(in text: String) -> [String] {
        let pattern = #"(?<![a-zа-я])[eе][\s\-]?(\d{3,4})[a-z]?"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        var seen: [String] = []
        for match in regex.matches(in: text, range: range) {
            guard let numberRange = Range(match.range(at: 1), in: text) else { continue }
            let code = "E" + text[numberRange]
            if !seen.contains(code) { seen.append(code) }
        }
        return seen
    }
}

extension Nutrition {
    /// Доля калорий из каждой группы NOVA. Ключ `nil` — степень обработки неизвестна.
    static func kcalShareByNova(_ items: [(nova: Int?, kcal: Double)]) -> [Int?: Double] {
        let total = items.reduce(0) { $0 + $1.kcal }
        guard total > 0 else { return [:] }
        var result: [Int?: Double] = [:]
        for item in items {
            result[item.nova, default: 0] += item.kcal / total
        }
        return result
    }
}
