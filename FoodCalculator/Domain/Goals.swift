import Foundation

/// Цель на день. `nil` — цель по пункту не задана.
struct DailyGoal: Equatable {
    var kcal: Double?
    var protein: Double?
    var fat: Double?
    var carbs: Double?

    /// Цель задана хотя бы по одному пункту.
    var isSet: Bool {
        [kcal, protein, fat, carbs].contains { ($0 ?? 0) > 0 }
    }

    func value(for macro: Macro) -> Double? {
        let value: Double? = switch macro {
        case .kcal: kcal
        case .protein: protein
        case .fat: fat
        case .carbs: carbs
        }
        guard let value, value > 0 else { return nil }
        return value
    }

    /// Доля выполнения цели по пункту (1 = 100 %). `nil`, если цель не задана.
    func fraction(for macro: Macro, eaten: Nutrition) -> Double? {
        guard let goal = value(for: macro) else { return nil }
        return macro.value(in: eaten) / goal
    }
}

enum Macro: String, CaseIterable, Identifiable {
    case kcal, protein, fat, carbs

    var id: Self { self }

    var title: String {
        switch self {
        case .kcal: "Калории"
        case .protein: "Белки"
        case .fat: "Жиры"
        case .carbs: "Углеводы"
        }
    }

    var shortTitle: String {
        switch self {
        case .kcal: "Ккал"
        case .protein: "Б"
        case .fat: "Ж"
        case .carbs: "У"
        }
    }

    var unit: String { self == .kcal ? "ккал" : "г" }

    func value(in nutrition: Nutrition) -> Double {
        switch self {
        case .kcal: nutrition.kcal
        case .protein: nutrition.protein
        case .fat: nutrition.fat
        case .carbs: nutrition.carbs
        }
    }

    func formatted(_ value: Double) -> String {
        self == .kcal ? value.formattedKcal : value.formattedAmount
    }
}

enum GoalProgress {
    /// Оттенок от красного (0 %) через жёлтый (50 %) к зелёному (100 % и больше).
    /// Значение hue для `Color(hue:saturation:brightness:)`.
    static func hue(for fraction: Double) -> Double {
        let clamped = min(max(fraction, 0), 1)
        return clamped * (1.0 / 3.0)
    }
}

extension NutritionGoal {
    var dailyGoal: DailyGoal {
        DailyGoal(kcal: kcal, protein: protein, fat: fat, carbs: carbs)
    }
}

extension Array where Element == NutritionGoal {
    /// Цель, действовавшая в указанный день. Массив должен быть отсортирован по `effectiveFrom`.
    /// Для дней до первой цели берётся первая цель — чтобы история сразу считалась в процентах.
    func goal(on day: Date, calendar: Calendar = .current) -> DailyGoal? {
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
        let goal = last(where: { $0.effectiveFrom < end }) ?? first
        guard let daily = goal?.dailyGoal, daily.isSet else { return nil }
        return daily
    }
}
