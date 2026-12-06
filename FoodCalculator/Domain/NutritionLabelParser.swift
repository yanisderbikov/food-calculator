import Foundation

/// Что удалось прочитать с этикетки. `nil` — значение не нашли.
struct LabelNutrition: Equatable {
    var basis: NutritionBasis?
    /// Вес (объём) порции, если на этикетке он указан.
    var portionWeight: Double?
    var protein: Double?
    var fat: Double?
    var carbs: Double?
    var kcal: Double?

    var isEmpty: Bool {
        protein == nil && fat == nil && carbs == nil && kcal == nil
    }

    var hasAllMacros: Bool {
        protein != nil && fat != nil && carbs != nil
    }

    /// Дополняет пустые поля значениями из `other`; найденное не трогает.
    func filling(from other: LabelNutrition) -> LabelNutrition {
        LabelNutrition(
            basis: basis ?? other.basis,
            portionWeight: portionWeight ?? other.portionWeight,
            protein: protein ?? other.protein,
            fat: fat ?? other.fat,
            carbs: carbs ?? other.carbs,
            kcal: kcal ?? other.kcal
        )
    }
}

/// Разбирает распознанный текст этикетки: «Пищевая ценность в 100 г: белки 3 г,
/// жиры 3,2 г, углеводы 4,7 г. Энергетическая ценность 60 ккал/251 кДж».
/// Понимает русские и английские этикетки, таблицы в несколько колонок
/// (берёт первую — обычно это 100 г) и пересчитывает кДж в ккал.
enum NutritionLabelParser {
    static func parse(_ rawText: String) -> LabelNutrition {
        let text = normalize(rawText)
        let basis = detectBasis(in: text)
        let masked = maskBasisPhrases(in: text)

        var result = LabelNutrition(
            basis: basis,
            portionWeight: portionWeight(in: text),
            protein: macro(.protein, in: masked),
            fat: macro(.fat, in: masked),
            carbs: macro(.carbs, in: masked),
            kcal: kcal(in: masked)
        )

        // На 100 г не бывает больше 100 г белка/жира/углеводов и больше ~900 ккал —
        // такие числа почти наверняка ошибка распознавания (потерялась запятая).
        if basis != .portion {
            for keyPath in [\LabelNutrition.protein, \.fat, \.carbs] where (result[keyPath: keyPath] ?? 0) > 100 {
                result[keyPath: keyPath] = nil
            }
            if (result.kcal ?? 0) > 950 { result.kcal = nil }
        }
        return result
    }

    // MARK: - Нормализация

    static func normalize(_ text: String) -> String {
        var s = text.lowercased().replacingOccurrences(of: "ё", with: "е")
        // OCR часто читает ноль как букву «о»: «о,5 г» → «0,5 г».
        s = replace(#"(?<![\p{L}\d])[оo](?=[.,]\d)"#, in: s, with: "0")
        return s
    }

    // MARK: - Основа: 100 г / 100 мл / порция

    private static let hundredGrams = #"(?<![\d.,])100\s*(?:г|гр|грамм\p{L}*|g|gr)(?![\p{L}\d])"#
    private static let hundredMillilitres = #"(?<![\d.,])100\s*(?:мл|ml)(?![\p{L}\d])"#
    private static let portionKeyword =
        #"порци|serving|на упаковку|в упаковке|на бутылку|на банку|per pack|на 1 шт|на штуку|на 1 батончик|на батончик"#
    /// Слова перед «100 г», после которых это масса упаковки, а не основа для БЖУ.
    private static let netWeightMarkers = ["нетто", "net", "масса", "вес", "weight", "объем"]

    static func detectBasis(in text: String) -> NutritionBasis? {
        let grams = firstMatch(hundredGrams, in: text, excludingPreceding: netWeightMarkers)
        let millilitres = firstMatch(hundredMillilitres, in: text, excludingPreceding: netWeightMarkers)
        switch (grams, millilitres) {
        case let (g?, ml?): return g.location <= ml.location ? .per100g : .per100ml
        case (_?, nil): return .per100g
        case (nil, _?): return .per100ml
        case (nil, nil): break
        }
        return firstMatch(portionKeyword, in: text) != nil ? .portion : nil
    }

    /// «Порция 30 г», «serving size 1 cup (228g)», «на порцию (250 мл)».
    static func portionWeight(in text: String) -> Double? {
        let ns = text as NSString
        for keyword in matches(portionKeyword, in: text) {
            let start = keyword.range.upperBound
            let window = NSRange(location: start, length: min(40, ns.length - start))
            let pattern = #"(?<![\p{L}\d.,])(\d{1,4}(?:[.,]\d{1,2})?)\s*(?:г|гр|g|мл|ml)(?![\p{L}\d])"#
            if let match = matches(pattern, in: text, range: window).first,
               let value = number(ns.substring(with: match.range(at: 1))), value > 0 {
                return value
            }
        }
        return nil
    }

    /// Убирает «на 100 г», «/100 г», «per 100 ml», чтобы «100» не приняли за значение.
    private static func maskBasisPhrases(in text: String) -> String {
        replace(#"(?:на|в|per|за|/|\()\s*100\s*(?:г|гр|грамм\p{L}*|g|gr|мл|ml)(?![\p{L}\d])"#, in: text, with: " ")
    }

    // MARK: - Белки, жиры, углеводы

    enum Macro: CaseIterable {
        case protein, fat, carbs

        var pattern: String {
            switch self {
            case .protein: #"(?<!\p{L})(?:белк(?:и|ов|а)?|белок|протеин\p{L}*|proteins?|proteine)(?!\p{L})"#
            case .fat: #"(?<!\p{L})(?:жир(?:ы|ов|а)?|fats?|lipides?)(?!\p{L})"#
            case .carbs: #"(?<!\p{L})(?:углевод(?:ы|ов|а)?|carbohydrates?|carbohydrate|carbs|glucides)(?!\p{L})"#
            }
        }
    }

    /// Слова перед «жиры»/«углеводы», после которых это подпункт, а не итог:
    /// «в т.ч. насыщенные жиры», «saturated fat», «calories from fat».
    private static let subItemMarkers = ["насыщ", "транс", "trans", "saturat", "of which", "в т.ч", "в том числе", "poly", "mono", "ненасыщ", "from"]

    /// Ключевые слова пищевой ценности: значения ищем сначала после них,
    /// чтобы не зацепить «растительный жир» из состава.
    private static let nutritionAnchor =
        #"пищевая ценность|пищ\. ценность|энергетическая ценность|калорийность|nutrition|energy|average values|среднее содержание"#

    static func macro(_ macro: Macro, in text: String) -> Double? {
        let ns = text as NSString
        let allKeywords = Macro.allCases.flatMap { m in matches(m.pattern, in: text).map(\.range) }
            + matches(kcalKeyword, in: text).map(\.range)
        let anchor = firstMatch(nutritionAnchor, in: text)?.location ?? 0

        var fallback: Double?
        for keyword in matches(macro.pattern, in: text, excludingPreceding: subItemMarkers) {
            let start = keyword.range.upperBound
            // Значение ищем до следующего названия (чтобы не взять число соседа) и не дальше 30 символов.
            let nextKeyword = allKeywords.map(\.location).filter { $0 >= start }.min() ?? ns.length
            let end = min(nextKeyword, start + 30, ns.length)
            guard let value = firstNumber(in: ns, range: NSRange(location: start, length: end - start)) else { continue }
            if keyword.range.location >= anchor { return value }
            fallback = fallback ?? value
        }
        return fallback
    }

    // MARK: - Калории

    private static let kcalUnit = #"(?:ккал|kcal|kkal|ккал\.)"#
    private static let kcalKeyword = #"энергетическая ценность|калорийность|energy|calories|энерг\. ценность"#

    static func kcal(in text: String) -> Double? {
        let ns = text as NSString
        let num = #"(?<![\p{L}\d.,])(\d{1,4}(?:[.,]\d{1,2})?)"#

        // «250 ккал», «60 kcal»
        if let match = matches(num + #"\s*"# + kcalUnit, in: text).first {
            return number(ns.substring(with: match.range(at: 1)))
        }
        // «ккал 250», «ккал/кДж: 250/1046»
        if let match = matches(kcalUnit + #"[^\d]{0,15}?"# + num, in: text).first {
            return number(ns.substring(with: match.range(at: 1)))
        }
        // Только кДж: «1046 кДж» → ккал
        if let match = matches(num + #"\s*(?:кдж|kj)(?!\p{L})"#, in: text).first,
           let kj = number(ns.substring(with: match.range(at: 1))) {
            return (kj / 4.184).rounded()
        }
        // «Калорийность 250», «Calories 250»
        for keyword in matches(kcalKeyword, in: text) {
            let start = keyword.range.upperBound
            let range = NSRange(location: start, length: min(30, ns.length - start))
            if let value = firstNumber(in: ns, range: range) { return value }
        }
        return nil
    }

    // MARK: - Помощники

    private static func firstNumber(in ns: NSString, range: NSRange) -> Double? {
        let pattern = #"(?<![\p{L}\d.,])(\d{1,4}(?:[.,]\d{1,2})?)(?!\d)"#
        guard let match = matches(pattern, in: ns as String, range: range).first else { return nil }
        return number(ns.substring(with: match.range(at: 1)))
    }

    private static func number(_ string: String) -> Double? {
        Double(string.replacingOccurrences(of: ",", with: "."))
    }

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // Шаблоны — константы в коде, ошибка в них ловится тестами.
        try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    private static func matches(_ pattern: String, in text: String, range: NSRange? = nil) -> [NSTextCheckingResult] {
        let range = range ?? NSRange(location: 0, length: (text as NSString).length)
        return regex(pattern).matches(in: text, range: range)
    }

    /// Совпадения, перед которыми (до ближайшей запятой/цифры/скобки) нет слов из `markers`.
    private static func matches(_ pattern: String, in text: String, excludingPreceding markers: [String]) -> [NSTextCheckingResult] {
        let ns = text as NSString
        return matches(pattern, in: text).filter { match in
            let from = max(0, match.range.location - 25)
            var before = ns.substring(with: NSRange(location: from, length: match.range.location - from))
            if let cut = before.lastIndex(where: { $0.isNumber || ",;:\n()".contains($0) }) {
                before = String(before[before.index(after: cut)...])
            }
            return !markers.contains { before.contains($0) }
        }
    }

    private static func firstMatch(_ pattern: String, in text: String, excludingPreceding markers: [String] = []) -> NSRange? {
        matches(pattern, in: text, excludingPreceding: markers).first?.range
    }

    private static func replace(_ pattern: String, in text: String, with template: String) -> String {
        regex(pattern).stringByReplacingMatches(
            in: text,
            range: NSRange(location: 0, length: (text as NSString).length),
            withTemplate: template
        )
    }
}
