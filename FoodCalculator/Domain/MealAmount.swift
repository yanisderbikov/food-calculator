import Foundation

/// Сколько съедено: в порциях рецепта (1 порция = весь рецепт) или в граммах.
enum MealAmount: Equatable {
    case portions(Double)
    case grams(Double)

    /// Быстрые варианты порций.
    static let portionPresets: [Double] = [0.25, 1.0 / 3.0, 0.5, 1, 1.5, 2]

    func grams(recipeWeight: Double) -> Double {
        switch self {
        case .portions(let portions): portions * recipeWeight
        case .grams(let grams): grams
        }
    }

    /// «¼», «⅓», «½», «1», «1½», «2»; прочее — числом.
    static func portionLabel(_ value: Double) -> String {
        let whole = Int(value.rounded(.down))
        let rest = value - Double(whole)
        let fraction: String? = switch rest {
        case let r where abs(r) < 0.01: ""
        case let r where abs(r - 0.25) < 0.01: "¼"
        case let r where abs(r - 1.0 / 3.0) < 0.01: "⅓"
        case let r where abs(r - 0.5) < 0.01: "½"
        case let r where abs(r - 2.0 / 3.0) < 0.01: "⅔"
        case let r where abs(r - 0.75) < 0.01: "¾"
        default: nil
        }
        guard let fraction else { return value.formattedAmount }
        if whole == 0 { return fraction.isEmpty ? "0" : fraction }
        return "\(whole)\(fraction)"
    }
}
