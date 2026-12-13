import Foundation

/// Встроенная таблица частых продуктов (ориентировочные значения на 100 г, по открытым
/// таблицам состава). Нужна, чтобы «съел гречку с курицей» работало без сети и без ИИ.
struct GenericFood: Equatable {
    var name: String
    /// Основы слов для поиска в речи: «гречк» найдёт «гречку», «гречкой», «гречка».
    var stems: [String]
    var per100g: Nutrition
    var nova: NovaGroup
    /// Вес одной штуки/порции, если её обычно считают штуками: «два яйца», «банан».
    var pieceGrams: Double?

    init(_ name: String, _ stems: [String], p: Double, f: Double, c: Double, kcal: Double, nova: NovaGroup, piece: Double? = nil) {
        self.name = name
        self.stems = stems
        self.per100g = Nutrition(protein: p, fat: f, carbs: c, kcal: kcal)
        self.nova = nova
        self.pieceGrams = piece
    }
}

enum GenericFoods {
    static let all: [GenericFood] = [
        // Крупы и гарниры (в готовом виде)
        GenericFood("Гречка варёная", ["гречк", "гречнев"], p: 4.5, f: 1.6, c: 25, kcal: 132, nova: .unprocessed, piece: 200),
        GenericFood("Рис варёный", ["рис"], p: 2.7, f: 0.3, c: 28, kcal: 130, nova: .unprocessed, piece: 200),
        GenericFood("Овсянка на воде", ["овсян", "овсянк", "геркулес"], p: 3, f: 1.7, c: 15, kcal: 88, nova: .unprocessed, piece: 250),
        GenericFood("Макароны варёные", ["макарон", "паст", "спагетти"], p: 5, f: 1, c: 30, kcal: 150, nova: .processed, piece: 200),
        GenericFood("Картофель варёный", ["картош", "картофел"], p: 2, f: 0.1, c: 17, kcal: 82, nova: .unprocessed, piece: 100),
        GenericFood("Картофельное пюре", ["пюре", "картофел", "картош"], p: 2, f: 3.5, c: 15, kcal: 100, nova: .processed, piece: 200),
        GenericFood("Картофель фри", ["фри", "картофел", "картош"], p: 3.4, f: 15, c: 41, kcal: 312, nova: .ultraProcessed, piece: 110),
        GenericFood("Булгур варёный", ["булгур"], p: 3.1, f: 0.2, c: 19, kcal: 83, nova: .unprocessed, piece: 200),
        GenericFood("Киноа варёная", ["киноа"], p: 4.4, f: 1.9, c: 21, kcal: 120, nova: .unprocessed, piece: 200),
        GenericFood("Хлеб белый", ["хлеб", "батон", "булк"], p: 8, f: 3, c: 49, kcal: 265, nova: .processed, piece: 30),
        GenericFood("Хлеб ржаной", ["ржан", "бородинск"], p: 6.6, f: 1.2, c: 34, kcal: 175, nova: .processed, piece: 30),
        GenericFood("Лаваш", ["лаваш"], p: 9, f: 1, c: 56, kcal: 275, nova: .processed, piece: 60),
        // Мясо, рыба, яйца
        GenericFood("Куриная грудка", ["курин", "куриц", "грудк", "филе"], p: 31, f: 3.6, c: 0, kcal: 165, nova: .unprocessed, piece: 150),
        GenericFood("Говядина тушёная", ["говядин", "говяж"], p: 26, f: 15, c: 0, kcal: 250, nova: .unprocessed, piece: 150),
        GenericFood("Свинина", ["свинин", "свин"], p: 25, f: 20, c: 0, kcal: 280, nova: .unprocessed, piece: 150),
        GenericFood("Индейка", ["индейк", "индюш"], p: 29, f: 2, c: 0, kcal: 135, nova: .unprocessed, piece: 150),
        GenericFood("Котлета домашняя", ["котлет"], p: 18, f: 14, c: 8, kcal: 230, nova: .processed, piece: 90),
        GenericFood("Колбаса варёная", ["колбас", "докторск"], p: 12, f: 25, c: 2, kcal: 280, nova: .ultraProcessed, piece: 30),
        GenericFood("Сосиски", ["сосис", "сардел"], p: 11, f: 24, c: 2, kcal: 265, nova: .ultraProcessed, piece: 50),
        GenericFood("Бекон", ["бекон"], p: 14, f: 42, c: 1, kcal: 440, nova: .processed, piece: 15),
        GenericFood("Лосось", ["лосос", "семг", "форел"], p: 20, f: 13, c: 0, kcal: 208, nova: .unprocessed, piece: 150),
        GenericFood("Тунец консервированный", ["тунец", "тунц"], p: 24, f: 1, c: 0, kcal: 110, nova: .processed, piece: 100),
        GenericFood("Рыба белая", ["рыб", "треск", "минтай", "хек"], p: 18, f: 1, c: 0, kcal: 85, nova: .unprocessed, piece: 150),
        GenericFood("Креветки", ["кревет"], p: 24, f: 0.3, c: 0.2, kcal: 99, nova: .unprocessed, piece: 100),
        GenericFood("Яйцо", ["яйц", "яиц", "яичниц", "омлет"], p: 12.7, f: 10.9, c: 0.7, kcal: 155, nova: .unprocessed, piece: 55),
        // Молочное
        GenericFood("Творог 5%", ["творог", "творож"], p: 17, f: 5, c: 3, kcal: 121, nova: .unprocessed, piece: 180),
        GenericFood("Молоко 2,5%", ["молок"], p: 2.8, f: 2.5, c: 4.7, kcal: 52, nova: .unprocessed, piece: 250),
        GenericFood("Кефир 2,5%", ["кефир"], p: 2.9, f: 2.5, c: 4, kcal: 53, nova: .unprocessed, piece: 250),
        GenericFood("Йогурт натуральный", ["йогурт"], p: 5, f: 3.2, c: 3.5, kcal: 66, nova: .unprocessed, piece: 150),
        GenericFood("Сыр твёрдый", ["сыр"], p: 25, f: 29, c: 0, kcal: 360, nova: .processed, piece: 20),
        GenericFood("Сметана 15%", ["сметан"], p: 2.6, f: 15, c: 3, kcal: 158, nova: .processed, piece: 20),
        GenericFood("Сливочное масло", ["сливочн"], p: 0.5, f: 82.5, c: 0.8, kcal: 748, nova: .culinaryIngredient, piece: 10),
        // Овощи, фрукты, орехи
        GenericFood("Овощной салат", ["салат"], p: 1.2, f: 0.2, c: 4, kcal: 22, nova: .unprocessed, piece: 150),
        GenericFood("Огурец", ["огур"], p: 0.8, f: 0.1, c: 2.5, kcal: 14, nova: .unprocessed, piece: 100),
        GenericFood("Помидор", ["помидор", "томат"], p: 0.9, f: 0.2, c: 3.9, kcal: 20, nova: .unprocessed, piece: 120),
        GenericFood("Брокколи", ["брокколи"], p: 2.8, f: 0.4, c: 7, kcal: 34, nova: .unprocessed, piece: 150),
        GenericFood("Морковь", ["морков"], p: 0.9, f: 0.2, c: 9.6, kcal: 41, nova: .unprocessed, piece: 80),
        GenericFood("Авокадо", ["авокадо"], p: 2, f: 15, c: 9, kcal: 160, nova: .unprocessed, piece: 150),
        GenericFood("Яблоко", ["яблок", "яблоч"], p: 0.3, f: 0.2, c: 14, kcal: 52, nova: .unprocessed, piece: 180),
        GenericFood("Банан", ["банан"], p: 1.1, f: 0.3, c: 23, kcal: 96, nova: .unprocessed, piece: 120),
        GenericFood("Апельсин", ["апельсин", "мандарин"], p: 0.9, f: 0.1, c: 12, kcal: 47, nova: .unprocessed, piece: 150),
        GenericFood("Груша", ["груш"], p: 0.4, f: 0.3, c: 15, kcal: 57, nova: .unprocessed, piece: 170),
        GenericFood("Ягоды", ["ягод", "клубник", "черник", "малин"], p: 0.8, f: 0.4, c: 9, kcal: 45, nova: .unprocessed, piece: 100),
        GenericFood("Орехи", ["орех", "миндал", "кешью", "фундук"], p: 18, f: 55, c: 14, kcal: 610, nova: .unprocessed, piece: 30),
        GenericFood("Сухофрукты", ["изюм", "курага", "финик", "чернослив"], p: 2.5, f: 0.5, c: 66, kcal: 280, nova: .unprocessed, piece: 30),
        // Готовое и сладкое
        GenericFood("Борщ", ["борщ"], p: 2.5, f: 2.5, c: 6, kcal: 55, nova: .processed, piece: 300),
        GenericFood("Суп куриный", ["суп", "курин"], p: 3, f: 1.5, c: 4, kcal: 40, nova: .processed, piece: 300),
        GenericFood("Пельмени", ["пельмен"], p: 12, f: 12, c: 29, kcal: 275, nova: .ultraProcessed, piece: 12),
        GenericFood("Пицца", ["пицц"], p: 11, f: 10, c: 33, kcal: 266, nova: .ultraProcessed, piece: 110),
        GenericFood("Бургер", ["бургер", "гамбургер", "чизбургер"], p: 13, f: 12, c: 25, kcal: 260, nova: .ultraProcessed, piece: 200),
        GenericFood("Шаурма", ["шаурм", "шаверм"], p: 10, f: 10, c: 20, kcal: 215, nova: .processed, piece: 350),
        GenericFood("Блины", ["блин", "блинчик"], p: 6, f: 8, c: 30, kcal: 220, nova: .processed, piece: 50),
        GenericFood("Сырники", ["сырник"], p: 15, f: 10, c: 18, kcal: 220, nova: .processed, piece: 60),
        GenericFood("Шоколад молочный", ["шоколад"], p: 7, f: 35, c: 55, kcal: 545, nova: .ultraProcessed, piece: 20),
        GenericFood("Печенье", ["печень"], p: 7, f: 18, c: 68, kcal: 460, nova: .ultraProcessed, piece: 15),
        GenericFood("Торт", ["торт", "пирожн"], p: 5, f: 20, c: 50, kcal: 400, nova: .ultraProcessed, piece: 100),
        GenericFood("Мороженое", ["морожен", "пломбир"], p: 3.5, f: 12, c: 22, kcal: 210, nova: .ultraProcessed, piece: 80),
        GenericFood("Чипсы", ["чипс"], p: 6, f: 34, c: 53, kcal: 536, nova: .ultraProcessed, piece: 30),
        GenericFood("Протеиновый батончик", ["батончик"], p: 20, f: 10, c: 40, kcal: 350, nova: .ultraProcessed, piece: 50),
        // Напитки (на 100 мл)
        GenericFood("Кофе с молоком", ["капучино", "латте", "кофе"], p: 1.6, f: 1.5, c: 2.4, kcal: 30, nova: .processed, piece: 250),
        GenericFood("Сок фруктовый", ["сок"], p: 0.5, f: 0.1, c: 10, kcal: 45, nova: .processed, piece: 250),
        GenericFood("Газировка сладкая", ["кола", "газировк", "лимонад", "пепси", "спрайт", "фанта"], p: 0, f: 0, c: 10.6, kcal: 42, nova: .ultraProcessed, piece: 330),
        GenericFood("Пиво", ["пив"], p: 0.5, f: 0, c: 3.6, kcal: 43, nova: .ultraProcessed, piece: 500),
    ]

    /// Ищет продукт по фразе. Побеждает продукт с наибольшей суммой совпавших основ,
    /// чтобы «картофель фри» нашёл фри, а не варёный картофель, а «сырники» — не сыр.
    static func match(_ phrase: String) -> GenericFood? {
        let text = phrase.lowercased().replacingOccurrences(of: "ё", with: "е")
        let words = text.split(whereSeparator: { !$0.isLetter }).map(String.init)
        var best: (food: GenericFood, score: Int)?
        for food in all {
            var score = 0
            for word in words {
                // Совпадение по началу слова, чтобы «рис» не находился в «барбарис».
                let longest = food.stems
                    .map { $0.replacingOccurrences(of: "ё", with: "е") }
                    .filter { word.hasPrefix($0) }
                    .map(\.count)
                    .max() ?? 0
                score += longest
            }
            if score > (best?.score ?? 0) {
                best = (food, score)
            }
        }
        return best?.food
    }
}
