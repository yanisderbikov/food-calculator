import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Подстраховка парсера: если правилами не нашли всё БЖУ, просим встроенную
/// модель Apple Intelligence (Foundation Models, iOS 26+) разобрать тот же текст.
/// Модель работает на самом iPhone, текст никуда не отправляется.
/// На устройствах без Apple Intelligence просто возвращает `nil`.
enum LabelAIExtractor {
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }

    static func extract(from text: String) async -> LabelNutrition? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
            return await OnDeviceLabelModel.extract(from: text)
        }
        #endif
        return nil
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
private enum OnDeviceLabelModel {
    @Generable
    enum Basis {
        case per100g
        case per100ml
        case perServing
    }

    @Generable(description: "Nutrition facts read from a food package label")
    struct Facts {
        @Guide(description: "What the numbers refer to: per 100 g, per 100 ml (drinks) or per serving/package")
        var basis: Basis
        @Guide(description: "Serving size in grams or millilitres, if the label states it")
        var servingSize: Double?
        @Guide(description: "Protein in grams")
        var protein: Double?
        @Guide(description: "Total fat in grams (not saturated fat)")
        var fat: Double?
        @Guide(description: "Total carbohydrates in grams (not sugars)")
        var carbs: Double?
        @Guide(description: "Energy in kilocalories (kcal), not kilojoules")
        var kcal: Double?
    }

    static func extract(from text: String) async -> LabelNutrition? {
        let session = LanguageModelSession(instructions: """
            You read OCR text of a food package nutrition label. The text may be in Russian or English \
            and may contain recognition errors. Russian words: белки = protein, жиры = fat, \
            углеводы = carbohydrates, ккал = kcal, кДж = kJ, порция = serving, 100 г = 100 g, 100 мл = 100 ml. \
            If the table has several columns, use the first one (usually per 100 g or 100 ml). \
            Use a decimal point for decimals. Leave a value empty if it is not on the label. \
            If only kilojoules are given, convert them to kilocalories by dividing by 4.184.
            """)
        do {
            let facts = try await session.respond(
                to: "Label text:\n\(text)",
                generating: Facts.self
            ).content
            let basis: NutritionBasis = switch facts.basis {
            case .per100g: .per100g
            case .per100ml: .per100ml
            case .perServing: .portion
            }
            return LabelNutrition(
                basis: basis,
                portionWeight: facts.servingSize.flatMap { $0 > 0 ? $0 : nil },
                protein: facts.protein.flatMap(valid),
                fat: facts.fat.flatMap(valid),
                carbs: facts.carbs.flatMap(valid),
                kcal: facts.kcal.flatMap(valid)
            )
        } catch {
            return nil
        }
    }

    private static func valid(_ value: Double) -> Double? {
        value.isFinite && value >= 0 ? value : nil
    }
}
#endif
