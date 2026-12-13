import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Встроенная модель Apple Intelligence (Foundation Models, iOS 26+). Работает на iPhone,
/// бесплатно и без сети. На устройствах без Apple Intelligence все методы возвращают `nil`,
/// и приложение обходится правилами (`VoiceMealParser`, `GenericFoods`).
enum OnDeviceAI {
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }

    /// Фраза → намерение и список продуктов.
    static func parse(_ phrase: String) async -> VoiceIntent? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
            return await FoundationModelsAI.parse(phrase)
        }
        #endif
        return nil
    }

    /// Приблизительные БЖУ и степень обработки для еды, которой нет в справочниках.
    /// `context` — подсказки: распознанный текст с упаковки, метки классификатора фото.
    static func estimate(food name: String, context: String? = nil) async -> FoodCandidate? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
            return await FoundationModelsAI.estimate(food: name, context: context)
        }
        #endif
        return nil
    }

    /// Короткий ответ про итоги дня человеческим языком.
    static func summarize(facts: String) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
            return await FoundationModelsAI.summarize(facts: facts)
        }
        #endif
        return nil
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
private enum FoundationModelsAI {
    @Generable
    enum Intent {
        case logFood
        case askSummary
        case undoLast
        case unknown
    }

    @Generable(description: "One food or drink the user mentioned")
    struct Item {
        @Guide(description: "Food name in Russian, nominative case, e.g. 'гречка', 'куриная грудка', 'яйцо'")
        var name: String
        @Guide(description: "Amount in grams (or millilitres for drinks) if the user said it, otherwise empty")
        var grams: Double?
        @Guide(description: "Number of pieces or servings if the user said a count without units, e.g. 'два яйца' = 2")
        var count: Double?
    }

    @Generable(description: "What the user said to a food diary app")
    struct Parsed {
        @Guide(description: "logFood: user tells what they ate or drank. askSummary: asks about their totals, progress or diet. undoLast: asks to delete the last entry.")
        var intent: Intent
        @Guide(description: "Every separate food item for logFood, empty otherwise. A dish with a side ('гречка с курицей') is two items.")
        var items: [Item]
    }

    static func parse(_ phrase: String) async -> VoiceIntent? {
        let session = LanguageModelSession(instructions: """
            You parse short Russian voice messages for a food diary. The text comes from speech \
            recognition and can contain mistakes. Words like 'грамм', 'г', 'гр' mean grams; \
            'мл', 'литр' — millilitres (1 l = 1000 ml). Never invent amounts the user did not say.
            """)
        do {
            let parsed = try await session.respond(to: phrase, generating: Parsed.self).content
            switch parsed.intent {
            case .askSummary: return .askSummary
            case .undoLast: return .undoLast
            case .unknown: return .unknown
            case .logFood:
                let items = parsed.items.compactMap { item -> ParsedFoodItem? in
                    let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return nil }
                    return ParsedFoodItem(
                        name: name.lowercased(),
                        grams: item.grams.flatMap { $0 > 0 && $0.isFinite ? $0 : nil },
                        count: item.count.flatMap { $0 > 0 && $0.isFinite ? $0 : nil }
                    )
                }
                return items.isEmpty ? .unknown : .logFood(items)
            }
        } catch {
            return nil
        }
    }

    @Generable
    enum Processing {
        case unprocessed
        case culinaryIngredient
        case processed
        case ultraProcessed
    }

    @Generable(description: "Typical nutrition facts of a food")
    struct Estimate {
        @Guide(description: "Short food name in Russian")
        var name: String
        @Guide(description: "Protein, grams per 100 g", .range(0...100))
        var protein: Double
        @Guide(description: "Fat, grams per 100 g", .range(0...100))
        var fat: Double
        @Guide(description: "Carbohydrates, grams per 100 g", .range(0...100))
        var carbs: Double
        @Guide(description: "Energy, kcal per 100 g", .range(0...900))
        var kcal: Double
        @Guide(description: "NOVA processing level")
        var processing: Processing
        @Guide(description: "Typical weight of one serving or piece in grams", .range(1...1000))
        var servingGrams: Double
    }

    static func estimate(food name: String, context: String?) async -> FoodCandidate? {
        let session = LanguageModelSession(instructions: """
            You are a nutrition reference. Give typical values for the food as usually eaten \
            (cooked if it is normally cooked). NOVA: unprocessed = fresh, frozen, cooked whole foods; \
            culinaryIngredient = oils, sugar, salt, flour; processed = cheese, canned food, fresh bread; \
            ultraProcessed = industrial snacks, sweets, sausages, soda, fast food, instant meals.
            """)
        var prompt = "Food: \(name)"
        if let context, !context.isEmpty { prompt += "\nExtra hints: \(context.prefix(1500))" }
        do {
            let e = try await session.respond(to: prompt, generating: Estimate.self).content
            let nova: NovaGroup = switch e.processing {
            case .unprocessed: .unprocessed
            case .culinaryIngredient: .culinaryIngredient
            case .processed: .processed
            case .ultraProcessed: .ultraProcessed
            }
            return FoodCandidate(
                name: e.name.isEmpty ? name : e.name,
                per100g: Nutrition(protein: e.protein, fat: e.fat, carbs: e.carbs, kcal: e.kcal),
                grams: e.servingGrams,
                nova: nova,
                source: .aiEstimate
            )
        } catch {
            return nil
        }
    }

    static func summarize(facts: String) async -> String? {
        let session = LanguageModelSession(instructions: """
            You are a friendly nutrition coach inside a food diary app. Answer in Russian, \
            2–3 short sentences, no lists, no markdown. Use only the numbers given. \
            Give one concrete tip if it helps.
            """)
        return try? await session.respond(to: facts).content
    }
}
#endif
