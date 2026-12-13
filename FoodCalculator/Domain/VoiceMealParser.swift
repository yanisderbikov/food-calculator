import Foundation

/// Одна позиция из фразы: «200 г гречки», «два яйца», «маленькое яблоко».
struct ParsedFoodItem: Equatable {
    var name: String
    /// Граммы, если их назвали (или миллилитры — для напитков 1 мл ≈ 1 г).
    var grams: Double?
    /// Количество штук/порций, если назвали без единиц: «два яйца».
    var count: Double?
    /// «Маленькое» — 0,7, «большое» — 1,4 от обычной штуки.
    var sizeFactor: Double = 1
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

/// Разбор фразы — несколько слоёв, каждый делает одно дело и тестируется отдельно:
/// 1. `normalize` — регистр, «ё», десятичные запятые, «100гр.» → «100 гр»;
/// 2. `tokenize` — числа (в т. ч. словами: «сто пятьдесят», «полтора», «пол»), единицы
///    (г/кг/мл/л/шт, «стакан», «ложка»), размер («маленькое»), разделители, слова;
/// 3. `segment` — деление на блоки еды: по запятым и «и», а ещё там, где начинается новое
///    количество («100 гр овсянки 15 гр клюквы 1 яблоко» — три блока без единой запятой);
/// 4. `parseBlock` — блок → название, граммы/штуки, размер.
/// Дальше блоки идут в `FoodResolver` (поиск продукта) и `PortionSanity` (проверка порций).
/// Работает на любом iPhone без сети и без модели.
enum VoiceMealParser {
    static func parse(_ phrase: String) -> VoiceIntent {
        let text = normalize(phrase)
        guard !text.isEmpty else { return .unknown }

        if isUndo(text) { return .undoLast }
        if isSummaryQuestion(text) { return .askSummary }

        let items = segment(tokenize(text)).compactMap(parseBlock)
        return items.isEmpty ? .unknown : .logFood(items)
    }

    // MARK: - Слой 1. Нормализация

    static func normalize(_ phrase: String) -> String {
        phrase.lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .replacingOccurrences(of: #"(\d),(\d)"#, with: "$1.$2", options: .regularExpression)
            // «100гр» → «100 гр», «2шт» → «2 шт».
            .replacingOccurrences(of: #"(\d)([a-zа-я])"#, with: "$1 $2", options: .regularExpression)
            // «100 гр. овсянки»: точка после сокращения — не конец фразы.
            .replacingOccurrences(of: #"(?<=[\s\d])(г|гр|кг|мл|л|шт|g|gr|kg|ml)\."#, with: "$1", options: .regularExpression)
            // «пол-литра», «пол-банана» → «пол литра».
            .replacingOccurrences(of: #"(?<![a-zа-я])пол-"#, with: "пол ", options: .regularExpression)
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

    // MARK: - Слой 2. Токены

    enum Token: Equatable {
        case number(Double)
        /// Единица веса/объёма: сколько граммов в одной.
        case unit(Double)
        /// «шт», «штуки», «порция» — считаем штуками.
        case piece
        /// Бытовая мера: стакан 250 г, ложка 15 г.
        case household(Double)
        /// Размер штуки: маленькое 0,7, большое 1,4.
        case size(Double)
        /// Жёсткий разделитель: запятая, «и», «плюс».
        case separator
        /// «с», «со»: «гречка с курицей» — две позиции, «кофе с молоком» — одна.
        case with
        case word(String)
    }

    static func tokenize(_ text: String) -> [Token] {
        // Числа (в т. ч. 1.5), слова и знаки-разделители.
        let raw = text.matches(of: /\d+(?:\.\d+)?|[a-zа-я]+|[,;.!?]/).map { String($0.output) }

        var tokens: [Token] = []
        var index = 0
        while index < raw.count {
            let word = raw[index]
            defer { index += 1 }

            if [",", ";", ".", "!", "?"].contains(word) || hardSeparatorWords.contains(word) {
                tokens.append(.separator)
                continue
            }
            if word == "с" || word == "со" {
                tokens.append(.with)
                continue
            }
            if let value = Double(word) {
                tokens.append(.number(value))
                continue
            }
            if let value = numberWords[word] {
                // «сто пятьдесят пять» → 155: складываем, пока следующие слова меньше.
                var total = value
                var last = value
                while index + 1 < raw.count, let next = numberWords[raw[index + 1]], next < last, last >= 20 {
                    total += next
                    last = next
                    index += 1
                }
                tokens.append(.number(total))
                continue
            }
            // «полбанана», «полстакана», «полкило»: «пол» слитно.
            if word.hasPrefix("пол"), word.count > 4 {
                let rest = String(word.dropFirst(3))
                if unitInGrams(rest) != nil || householdGrams(rest) != nil || GenericFoods.search(rest) != nil {
                    tokens.append(.number(0.5))
                    tokens.append(token(forWord: rest))
                    continue
                }
            }
            tokens.append(token(forWord: word))
        }
        return tokens
    }

    private static func token(forWord word: String) -> Token {
        if let grams = unitInGrams(word) { return .unit(grams) }
        if isPieceWord(word) { return .piece }
        if let grams = householdGrams(word) { return .household(grams) }
        if let factor = sizeFactor(word) { return .size(factor) }
        return .word(word)
    }

    private static let hardSeparatorWords: Set<String> = ["и", "плюс", "еще", "также", "потом", "затем", "а", "да"]

    private static let numberWords: [String: Double] = [
        "ноль": 0, "один": 1, "одна": 1, "одно": 1, "одну": 1, "два": 2, "две": 2, "три": 3, "четыре": 4,
        "пять": 5, "шесть": 6, "семь": 7, "восемь": 8, "девять": 9, "десять": 10,
        "одиннадцать": 11, "двенадцать": 12, "пятнадцать": 15, "двадцать": 20, "тридцать": 30,
        "сорок": 40, "пятьдесят": 50, "шестьдесят": 60, "семьдесят": 70, "восемьдесят": 80, "девяносто": 90,
        "сто": 100, "двести": 200, "триста": 300, "четыреста": 400, "пятьсот": 500,
        "шестьсот": 600, "семьсот": 700, "восемьсот": 800, "девятьсот": 900,
        "полтора": 1.5, "полторы": 1.5, "половина": 0.5, "половину": 0.5, "половинку": 0.5, "пол": 0.5,
        "пара": 2, "пару": 2, "пары": 2, "парочку": 2,
    ]

    /// Граммов в единице: «г», «гр», «грам», «грамм», «граммов», «кг», «мл», «литра», «g»…
    /// Распознавание речи пишет их по-разному, поэтому сравниваем по шаблону, а не списком.
    static func unitInGrams(_ word: String) -> Double? {
        let w = word.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        if w.wholeMatch(of: /(г|гр|грам+(а|ов|ах|ы)?|g|gr|grams?|мл|миллилитр(а|ов)?|ml)/) != nil { return 1 }
        if w.wholeMatch(of: /(кг|кило|килограм+(а|ов)?|kg|л|литр(а|ов)?|l)/) != nil { return 1000 }
        return nil
    }

    static func isPieceWord(_ word: String) -> Bool {
        word.wholeMatch(of: /(шт|штук(а|и)?|штучк(а|и|у)|порци(я|и|ю|й))/) != nil
    }

    /// Бытовые меры в граммах.
    static func householdGrams(_ word: String) -> Double? {
        let measures: [(stem: String, grams: Double)] = [
            ("стакан", 250), ("кружк", 300), ("чашк", 200), ("тарелк", 300), ("миск", 300),
            ("столов", 15), ("чайн", 5), ("ложк", 15), ("кусоч", 30), ("кусок", 50), ("куск", 50),
            ("ломтик", 20), ("ломт", 20), ("горст", 30), ("бутылк", 500), ("банк", 330), ("пачк", 200),
        ]
        return measures.first { word.hasPrefix($0.stem) }?.grams
    }

    static func sizeFactor(_ word: String) -> Double? {
        if ["маленьк", "небольш", "мелк"].contains(where: word.hasPrefix) { return 0.7 }
        if word.hasPrefix("средн") { return 1 }
        if word.hasPrefix("огромн") { return 1.8 }
        if ["больш", "крупн"].contains(where: word.hasPrefix) { return 1.4 }
        return nil
    }

    // MARK: - Слой 3. Блоки еды

    /// Добавки, которые после «с» — часть того же блюда: «кофе с молоком», «чай с сахаром».
    private static let addonStems = ["молок", "сливк", "сахар", "лимон", "мед"]

    static func segment(_ tokens: [Token]) -> [[Token]] {
        // Как человек строит фразу: «200 г гречки, 150 г курицы» (количество впереди)
        // или «гречка 200 г, курица 150» (название впереди). От этого зависит, где граница блока.
        let nameFirst = tokens.first { token in
            switch token {
            case .number, .unit, .household, .piece: true
            case let .word(w): !fillerWords.contains(w)
            default: false
            }
        }.map { if case .word = $0 { true } else { false } } ?? false

        var segments: [(tokens: [Token], joinedByWith: Bool)] = []
        var current: [Token] = []
        var currentJoined = false

        func flush() {
            if !current.isEmpty { segments.append((current, currentJoined)) }
            current = []
            currentJoined = false
        }

        for token in tokens {
            switch token {
            case .separator:
                flush()
            case .with:
                flush()
                currentJoined = true
            case .number where !nameFirst:
                // «100 г овсянки 15 г клюквы»: новое количество после названия — новый блок.
                if hasFood(current) { flush() }
                current.append(token)
            case let .word(w) where nameFirst && !fillerWords.contains(w) && hasFood(current) && hasQuantity(current):
                // «гречка 200 г курица 150»: новое название после количества — новый блок.
                // Хвост «2» в «гречка 200 г 2 яйца» относится уже к новому блоку.
                var carried: [Token] = []
                while let last = current.last, isLeadingQuantity(last), hasQuantity(Array(current.dropLast())) {
                    carried.insert(current.removeLast(), at: 0)
                }
                flush()
                current = carried + [token]
            default:
                current.append(token)
            }
        }
        flush()

        // Склейки: «яйца 2 штуки» — количество после названия; «кофе с молоком» — добавка.
        var result: [(tokens: [Token], hasQuantity: Bool)] = []
        for segment in segments {
            let quantity = segment.tokens.contains { if case .number = $0 { true } else { false } }
            if !hasFood(segment.tokens) {
                if quantity, let last = result.indices.last, !result[last].hasQuantity {
                    result[last].tokens += segment.tokens
                    result[last].hasQuantity = true
                }
                continue
            }
            if segment.joinedByWith, !quantity, let last = result.indices.last, isAddon(segment.tokens) {
                result[last].tokens += [.word("с")] + segment.tokens
                continue
            }
            result.append((segment.tokens, quantity))
        }
        return result.map(\.tokens)
    }

    private static func hasQuantity(_ segment: [Token]) -> Bool {
        segment.contains { switch $0 { case .number, .unit, .household, .piece: true; default: false } }
    }

    private static func isLeadingQuantity(_ token: Token) -> Bool {
        switch token { case .number, .size: true; default: false }
    }

    private static func hasFood(_ segment: [Token]) -> Bool {
        segment.contains { if case let .word(w) = $0 { !fillerWords.contains(w) } else { false } }
    }

    private static func isAddon(_ segment: [Token]) -> Bool {
        let words = segment.compactMap { if case let .word(w) = $0, !fillerWords.contains(w) { w } else { nil } }
        return words.count == 1 && addonStems.contains(where: { words[0].hasPrefix($0) })
    }

    // MARK: - Слой 4. Разбор блока

    static func parseBlock(_ tokens: [Token]) -> ParsedFoodItem? {
        var number: Double?
        var grams: Double?
        var count: Double?
        var size: Double = 1
        var nameWords: [String] = []

        for token in tokens {
            switch token {
            case let .number(value):
                number = (number ?? 0) + value
            case let .unit(perUnit), let .household(perUnit):
                grams = (number ?? 1) * perUnit
                number = nil
            case .piece:
                count = number ?? 1
                number = nil
            case let .size(factor):
                size = factor
            case let .word(word):
                if !fillerWords.contains(word) { nameWords.append(word) }
            case .separator, .with:
                break
            }
        }

        let name = nameWords.joined(separator: " ")
        guard !name.isEmpty else { return nil }
        if let number, grams == nil, count == nil {
            // «100 овсянки» без единиц — это граммы, а не 100 штук: столько штук не едят.
            if number >= PortionSanity.maxPieces {
                grams = number
            } else {
                count = number
            }
        }
        return ParsedFoodItem(name: name, grams: grams, count: count, sizeFactor: size)
    }

    static let fillerWords: Set<String> = [
        "я", "съел", "съела", "съели", "поел", "поела", "скушал", "скушала", "выпил", "выпила",
        "покушал", "покушала", "сожрал", "сожрала", "перекусил", "перекусила",
        "сегодня", "сейчас", "только", "что", "на", "в", "во", "за", "к", "из", "по",
        "завтрак", "завтрака", "обед", "ужин", "перекус", "полдник",
        "запиши", "добавь", "записать", "добавить", "пожалуйста", "у", "меня", "мне", "был", "была", "было",
        "были", "примерно", "около", "где", "то", "ну", "вот", "это", "тоже", "немного", "чуть",
        "уже", "там", "типа", "короче", "кажется", "наверное",
    ]
}

/// Защита от неадекватных порций: «100 штук овсянки», «25 кг», «0 г».
enum PortionSanity {
    /// Больше стольких «штук» не бывает — это наверняка граммы.
    static let maxPieces: Double = 20
    /// Самая большая разумная порция одной позиции.
    static let maxGrams: Double = 2000
    static let defaultGrams: Double = 100

    /// Итоговые граммы позиции: названные граммы, иначе штуки × вес штуки × размер,
    /// иначе обычная порция. Результат всегда в пределах 1…`maxGrams`.
    static func grams(for item: ParsedFoodItem, pieceGrams: Double?, maxGrams: Double = maxGrams) -> Double {
        let piece = (pieceGrams ?? defaultGrams) * item.sizeFactor
        let raw: Double
        if let grams = item.grams {
            raw = grams
        } else if let count = item.count {
            raw = count >= maxPieces ? count : count * piece
        } else {
            raw = piece
        }
        guard raw.isFinite, raw > 0 else { return pieceGrams ?? defaultGrams }
        return max(1, min(raw, max(maxGrams, pieceGrams ?? 0)).rounded())
    }
}
