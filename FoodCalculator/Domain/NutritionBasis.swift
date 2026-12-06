import Foundation

/// На что указаны значения БЖУ: на 100 г, на 100 мл или на порцию.
/// В базе продукт всегда хранится на 100 г — это только способ ввода.
enum NutritionBasis: String, CaseIterable, Identifiable {
    case per100g
    case per100ml
    case portion

    var id: Self { self }

    var title: String {
        switch self {
        case .per100g: "100 г"
        case .per100ml: "100 мл"
        case .portion: "Порция"
        }
    }

    /// Во сколько раз умножить значения, чтобы получить их на 100 г.
    /// Для напитков считаем 1 мл = 1 г. `nil` — для порции не задан вес.
    func factorPer100g(portionWeight: Double?) -> Double? {
        switch self {
        case .per100g, .per100ml:
            return 1
        case .portion:
            guard let portionWeight, portionWeight > 0 else { return nil }
            return 100 / portionWeight
        }
    }
}
