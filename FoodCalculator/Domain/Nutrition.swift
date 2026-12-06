import Foundation

/// БЖУ и калории. Чистая логика без UI и БД.
struct Nutrition: Equatable {
    var protein: Double
    var fat: Double
    var carbs: Double
    var kcal: Double

    static let zero = Nutrition(protein: 0, fat: 0, carbs: 0, kcal: 0)

    /// Оценка калорий по коэффициентам Этуотера: 4 ккал/г белка и углеводов, 9 ккал/г жира.
    static func estimatedKcal(protein: Double, fat: Double, carbs: Double) -> Double {
        protein * 4 + fat * 9 + carbs * 4
    }

    func scaled(by factor: Double) -> Nutrition {
        Nutrition(protein: protein * factor, fat: fat * factor, carbs: carbs * factor, kcal: kcal * factor)
    }

    static func + (lhs: Nutrition, rhs: Nutrition) -> Nutrition {
        Nutrition(
            protein: lhs.protein + rhs.protein,
            fat: lhs.fat + rhs.fat,
            carbs: lhs.carbs + rhs.carbs,
            kcal: lhs.kcal + rhs.kcal
        )
    }
}

extension Sequence where Element == Nutrition {
    var sum: Nutrition { reduce(.zero, +) }
}
