import UIKit
import Vision

/// Фото еды или упаковки → продукт с составом и оценкой. Всё распознавание — на iPhone:
/// - штрихкод (Vision `VNDetectBarcodesRequest`) → Open Food Facts;
/// - текст упаковки (Vision OCR) → таблица БЖУ (`NutritionLabelParser`) и состав (`NovaClassifier`);
/// - что на тарелке (встроенный классификатор Vision `VNClassifyImageRequest`, ~1300 классов,
///   включая блюда) → встроенный справочник или оценка Apple Intelligence.
enum FoodPhotoRecognizer {
    struct Analysis {
        var barcode: String?
        var lines: [String]
        /// Метки классификатора по убыванию уверенности (английские идентификаторы Vision).
        var labels: [(identifier: String, confidence: Float)]
    }

    enum RecognitionError: LocalizedError {
        case nothing

        var errorDescription: String? {
            "Не получилось понять, что на фото. Сними еду ближе при хорошем свете или назови её голосом."
        }
    }

    static func recognize(_ image: UIImage, openFoodFacts: OpenFoodFactsClient = .init()) async throws -> FoodCandidate {
        let analysis = try await analyze(image)

        if let barcode = analysis.barcode, let product = try? await openFoodFacts.product(barcode: barcode) {
            return product
        }

        let text = analysis.lines.joined(separator: "\n")
        if let fromLabel = await candidate(fromPackageText: text, barcode: analysis.barcode) {
            return fromLabel
        }

        if let dish = await candidate(fromLabels: analysis.labels, extraText: text) {
            return dish
        }
        throw RecognitionError.nothing
    }

    static func analyze(_ image: UIImage) async throws -> Analysis {
        guard let cgImage = image.cgImage else { return Analysis(barcode: nil, lines: [], labels: []) }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)

        return try await Task.detached(priority: .userInitiated) {
            let barcodes = VNDetectBarcodesRequest()
            let text = VNRecognizeTextRequest()
            text.recognitionLevel = .accurate
            text.recognitionLanguages = ["ru-RU", "en-US"]
            text.usesLanguageCorrection = true
            let classify = VNClassifyImageRequest()

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
            try handler.perform([barcodes, text, classify])

            let code = (barcodes.results ?? [])
                .first { [.ean13, .ean8, .upce, .code128].contains($0.symbology) }?
                .payloadStringValue
            let boxes = (text.results ?? []).compactMap { observation in
                observation.topCandidates(1).first.map {
                    RecognizedTextBox(text: $0.string, box: observation.boundingBox)
                }
            }
            let labels = (classify.results ?? [])
                .filter { $0.confidence > 0.1 }
                .prefix(10)
                .map { (identifier: $0.identifier, confidence: $0.confidence) }
            return Analysis(barcode: code, lines: LabelTextRecognizer.rows(from: boxes), labels: Array(labels))
        }.value
    }

    /// Упаковка: есть таблица пищевой ценности и/или состав.
    static func candidate(fromPackageText text: String, barcode: String?) async -> FoodCandidate? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 20 else { return nil }

        var label = NutritionLabelParser.parse(trimmed)
        if !label.hasAllMacros, let ai = await LabelAIExtractor.extract(from: trimmed) {
            label = label.filling(from: ai)
        }
        let ingredients = ingredientsText(in: trimmed)
        guard label.hasAllMacros || ingredients != nil else { return nil }

        let factor = (label.basis ?? .per100g).factorPer100g(portionWeight: label.portionWeight) ?? 1
        let protein = (label.protein ?? 0) * factor
        let fat = (label.fat ?? 0) * factor
        let carbs = (label.carbs ?? 0) * factor
        let kcal = label.kcal.map { $0 * factor } ?? Nutrition.estimatedKcal(protein: protein, fat: fat, carbs: carbs)
        let nova = ingredients.flatMap(NovaClassifier.classify)

        var name = "Продукт с этикетки"
        if let ai = await OnDeviceAI.estimate(food: "упакованный продукт", context: trimmed), !ai.name.isEmpty {
            name = ai.name
        }

        return FoodCandidate(
            name: name,
            barcode: barcode,
            per100g: Nutrition(protein: protein, fat: fat, carbs: carbs, kcal: kcal),
            grams: label.portionWeight ?? 100,
            nova: nova?.group,
            ingredientsText: ingredients,
            additives: nova?.additives ?? [],
            novaMarkers: nova?.markers ?? [],
            source: .label
        )
    }

    /// Текст после «Состав:» / «Ingredients:» до пищевой ценности.
    static func ingredientsText(in text: String) -> String? {
        let lower = text.lowercased()
        guard let start = ["состав", "ingredients", "інгредієнти"].compactMap({ lower.range(of: $0) }).first else {
            return nil
        }
        var tail = String(text[start.upperBound...])
        for stop in ["пищевая ценность", "энергетическая ценность", "nutrition", "хранить", "срок годности", "изготовитель"] {
            if let range = tail.lowercased().range(of: stop) {
                tail = String(tail[..<range.lowerBound])
            }
        }
        let cleaned = tail
            .trimmingCharacters(in: CharacterSet(charactersIn: ": ").union(.whitespacesAndNewlines))
            .replacingOccurrences(of: "\n", with: " ")
        return cleaned.count >= 3 ? cleaned : nil
    }

    /// Блюдо без упаковки: метка классификатора → наш справочник → оценка ИИ.
    static func candidate(fromLabels labels: [(identifier: String, confidence: Float)], extraText: String) async -> FoodCandidate? {
        let foodLabels = labels.compactMap { label in
            FoodLabelDictionary.russianName(for: label.identifier).map { (name: $0, confidence: label.confidence) }
        }
        guard let best = foodLabels.first else { return nil }

        if let generic = GenericFoods.match(best.name) {
            return FoodCandidate(
                name: generic.name,
                per100g: generic.per100g,
                grams: generic.pieceGrams ?? 150,
                nova: generic.nova,
                source: .builtIn
            )
        }
        let hints = "Image classifier labels: " + foodLabels.map(\.name).joined(separator: ", ")
            + (extraText.isEmpty ? "" : "\nText on photo: \(extraText)")
        if let estimate = await OnDeviceAI.estimate(food: best.name, context: hints) {
            return estimate
        }
        return nil
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
