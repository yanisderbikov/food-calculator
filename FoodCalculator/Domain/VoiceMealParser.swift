import Foundation

/// Одна позиция из фразы: «200 г гречки», «два яйца», «банан».
struct ParsedFoodItem: Equatable {
    var name: String
    /// Граммы, если их назвали (или миллилитры — для напитков 1 мл ≈ 1 г).
    var grams: Double?
    /// Количество штук/порций, если назвали без единиц: «два яйца».
    var count: Double?
}

/// Что пользователь хочет сказать фразой.
enum VoiceIntent: Equatable {
    /// «Съел 200 г гречки с курицей» — записать еду.
    case logFood([ParsedFoodItem])
    /// «Сколько я сегодня съел?», «Как я питаюсь?» — рассказать итог.
    case askSummary
    /// «Удали последнее» — отменить последнюю запись.
    case undoLast
    /// Ничего не поняли.
    case unknown
}

/// Разбор фразы правилами — работает на любом iPhone без сети и без модели.
/// Если на устройстве есть Apple Intelligence, сначала пробуем её (см. `OnDeviceAI`),
/// а этот парсер — запасной путь.
enum VoiceMealParser {
    static func parse(_ phrase: String) -> VoiceIntent {
        let text = normalize(phrase)
        guard !text.isEmpty else { return .unknown }

        if isUndo(text) { return .undoLast }
        if isSummaryQuestion(text) { return .askSummary }

        let items = splitItems(text).compactMap(parseItem)
        return items.isEmpty ? .unknown : .logFood(items)
    }

    static func normalize(_ phrase: String) -> String {
        phrase.lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .replacingOccurrences(of: #"(\d),(\d)"#, with: "$1.$2", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    private static func isUndo(_ text: String) -> Bool {
        (text.contains("удали") || text.contains("отмени") || text.contains("убери"))
            && (text.contains("последн") || text.contains("запис"))
    }

    private static func isSummaryQuestion(_ text: String) -> Bool {
        let markers = ["сколько я", "сколько съел", "сколько калор", "как я питаюсь", "статистик",
                       "итог", "сколько белк", "сколько осталось", "как у меня", "покажи прогресс"]
        return markers.contains { text.contains($0) }
    }

    /// «гречка с курицей, два яйца и банан» → ["гречка", "курицей", "два яйца", "банан"].
    static func splitItems(_ text: String) -> [String] {
        let separators = #"\s*(?:,|;|\.|\s+и\s+|\s+а\s+также\s+|\s+плюс\s+|\s+с\s+|\s+со\s+|\s+еще\s+)\s*"#
        return text
            .replacingOccurrences(of: separators, with: "|", options: .regularExpression)
            .split(separator: "|")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static let fillerWords: Set<String> = [
        "я", "съел", "съела", "поел", "поела", "скушал", "скушала", "выпил", "выпила", "покушал", "покушала",
        "сегодня", "сейчас", "только", "что", "на", "в", "за", "завтрак", "обед", "ужин", "перекус", "полдник",
        "запиши", "добавь", "записать", "добавить", "пожалуйста", "у", "меня", "был", "была", "было", "были",
        "примерно", "около", "где-то", "грамм", "граммов", "грамма", "гр", "г", "кг", "килограмм", "мл",
        "миллилитров", "литр", "литра", "л", "штук", "штуки", "штука", "шт", "порция", "порции", "порцию",
        "порций", "немного", "ну", "вот", "это", "ещё", "еще", "тоже", "небольшую", "большую", "одну",
    ]

    private static let numberWords: [String: Double] = [
        "один": 1, "одна": 1, "одно": 1, "одну": 1, "два": 2, "две": 2, "три": 3, "четыре": 4,
        "пять": 5, "шесть": 6, "семь": 7, "восемь": 8, "девять": 9, "десять": 10,
        "полтора": 1.5, "полторы": 1.5, "половина": 0.5, "половину": 0.5, "пол": 0.5,
        "пара": 2, "пару": 2, "сто": 100, "двести": 200, "триста": 300, "четыреста": 400,
        "пятьсот": 500, "шестьсот": 600, "семьсот": 700, "восемьсот": 800, "девятьсот": 900,
        "пятьдесят": 50, "сорок": 40, "тридцать": 30, "двадцать": 20, "шестьдесят": 60,
        "семьдесят": 70, "восемьдесят": 80, "девяносто": 90,
    ]

    /// Бытовые меры в граммах.
    private static let householdUnits: [(stem: String, grams: Double)] = [
        ("стакан", 250), ("кружк", 300), ("чашк", 200), ("тарелк", 300), ("миск", 300),
        ("столов", 15), ("чайн", 5), ("ложк", 15), ("кусоч", 30), ("кусок", 50), ("ломтик", 20),
        ("горст", 30), ("бутылк", 500), ("банк", 330),
    ]

    static func parseItem(_ segment: String) -> ParsedFoodItem? {
        var words = segment.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        var number: Double?
        var grams: Double?
        var household: Double?

        // «200г», «1.5кг» — число слитно с единицей.
        words = words.flatMap { word -> [String] in
            guard let match = word.firstMatch(of: /^(\d+(?:\.\d+)?)([a-zа-я]+)$/) else { return [word] }
            return [String(match.1), String(match.2)]
        }

        var index = 0
        var nameWords: [String] = []
        while index < words.count {
            let word = words[index]
            let next = index + 1 < words.count ? words[index + 1] : nil
            if let value = Double(word) ?? numberWords[word] {
                // «сто пятьдесят» → 150.
                if let next, let tail = numberWords[next], tail < value, value >= 20 {
                    number = value + tail
                    index += 2
                } else {
                    number = (number ?? 0) > 0 && value < (number ?? 0) ? (number ?? 0) + value : value
                    index += 1
                }
                continue
            }
            if let unitGrams = unitInGrams(word) {
                grams = (number ?? 1) * unitGrams
                number = nil
                index += 1
                continue
            }
            if let measure = householdUnits.first(where: { word.hasPrefix($0.stem) }) {
                household = (number ?? 1) * measure.grams
                number = nil
                index += 1
                continue
            }
            if !fillerWords.contains(word) {
                nameWords.append(word)
            }
            index += 1
        }

        let name = nameWords.joined(separator: " ")
        guard !name.isEmpty, name.contains(where: \.isLetter) else { return nil }
        return ParsedFoodItem(name: name, grams: grams ?? household, count: number)
    }

    private static func unitInGrams(_ word: String) -> Double? {
        switch word {
        case "г", "гр", "грамм", "граммов", "грамма", "граммах", "мл", "миллилитров", "миллилитра": 1
        case "кг", "килограмм", "килограмма", "кило", "л", "литр", "литра", "литров": 1000
        default: nil
        }
    }
}
