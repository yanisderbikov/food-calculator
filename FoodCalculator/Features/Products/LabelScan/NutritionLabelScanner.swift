import UIKit

/// Фото этикетки → БЖУ. Всё на устройстве: Vision распознаёт текст,
/// `NutritionLabelParser` разбирает его правилами, а если чего-то не хватило —
/// добирает встроенной моделью Apple Intelligence (если она есть на iPhone).
enum NutritionLabelScanner {
    struct Result: Equatable {
        var nutrition: LabelNutrition
        /// Часть значений подсказала Apple Intelligence.
        var usedAppleIntelligence: Bool
    }

    enum ScanError: LocalizedError {
        case noText
        case nothingFound

        var errorDescription: String? {
            switch self {
            case .noText:
                "На фото не нашли текста. Сфотографируй табличку с пищевой ценностью поближе и при хорошем свете."
            case .nothingFound:
                "Не нашли белки, жиры и углеводы. Попробуй снять табличку с пищевой ценностью крупнее."
            }
        }
    }

    static func scan(_ images: [UIImage]) async throws -> Result {
        var lines: [String] = []
        for image in images {
            lines += try await LabelTextRecognizer.recognizeLines(in: image)
        }
        let text = lines.joined(separator: "\n")
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ScanError.noText }

        var nutrition = NutritionLabelParser.parse(text)
        var usedAI = false
        if !nutrition.hasAllMacros || nutrition.basis == nil, let ai = await LabelAIExtractor.extract(from: text) {
            let filled = nutrition.filling(from: ai)
            usedAI = filled != nutrition
            nutrition = filled
        }

        guard !nutrition.isEmpty else { throw ScanError.nothingFound }
        return Result(nutrition: nutrition, usedAppleIntelligence: usedAI)
    }
}
