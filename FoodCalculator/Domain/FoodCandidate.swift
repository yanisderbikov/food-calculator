import Foundation

/// Распознанная еда, которую можно записать в дневник: голосом, по фото или штрихкоду.
/// Чистая модель без UI и БД.
struct FoodCandidate: Identifiable, Equatable {
    enum Source: String, Equatable {
        /// Продукт из своего справочника.
        case myProduct
        /// Свой рецепт.
        case myRecipe
        /// Встроенная таблица частых продуктов.
        case builtIn
        /// Открытая база Open Food Facts (по штрихкоду).
        case openFoodFacts
        /// Таблица на этикетке (распознана с фото).
        case label
        /// Оценка встроенной моделью на iPhone — приблизительно.
        case aiEstimate

        var title: String {
            switch self {
            case .myProduct: "Мой продукт"
            case .myRecipe: "Мой рецепт"
            case .builtIn: "Справочник"
            case .openFoodFacts: "Open Food Facts"
            case .label: "С этикетки"
            case .aiEstimate: "Оценка ИИ"
            }
        }

        var isApproximate: Bool { self == .aiEstimate }
    }

    var id = UUID()
    var name: String
    var brand: String?
    var barcode: String?
    var per100g: Nutrition
    var grams: Double
    var nova: NovaGroup?
    var nutriScore: String?
    var ingredientsText: String?
    var additives: [String] = []
    /// Почему такая группа NOVA: найденные маркеры ультраобработки.
    var novaMarkers: [String] = []
    var source: Source
    /// Для `myRecipe` — имя рецепта, по которому потом найдём объект в БД.
    var recipeName: String?
    /// Как это прозвучало во фразе: «клюквы». Показываем, если нашли не уверенно.
    var heardAs: String?
    /// Насколько уверены, что нашли то, что сказано: 1 — точно, меньше — проверь.
    var confidence: Double = 1

    /// Не нашли продукт или нашли неуверенно — карточка просит проверить.
    var needsReview: Bool {
        confidence < 0.8 || per100g.kcal <= 0 && per100g.protein + per100g.fat + per100g.carbs <= 0
    }

    var nutrition: Nutrition {
        per100g.scaled(by: grams / 100)
    }

    var score: FoodScore {
        FoodScore.evaluate(nova: nova, nutriScore: nutriScore, per100g: per100g, additivesCount: additives.count)
    }

    var displayName: String {
        guard let brand, !brand.isEmpty, !name.localizedCaseInsensitiveContains(brand) else { return name }
        return "\(name) · \(brand)"
    }
}

extension Array where Element == FoodCandidate {
    var totalNutrition: Nutrition { map(\.nutrition).sum }

    /// Оценка приёма пищи — средняя по калориям.
    var averageScore: Int? {
        let total = reduce(0) { $0 + $1.nutrition.kcal }
        guard total > 0 else { return nil }
        let weighted = reduce(0) { $0 + Double($1.score.value) * $1.nutrition.kcal }
        return Int((weighted / total).rounded())
    }
}
