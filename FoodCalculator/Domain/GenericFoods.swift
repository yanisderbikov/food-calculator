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
    static let all: [GenericFood] = base + more

    private static let base: [GenericFood] = [
        // Крупы и гарниры (в готовом виде)
        GenericFood("Гречка варёная", ["гречк", "гречнев"], p: 4.5, f: 1.6, c: 25, kcal: 132, nova: .unprocessed, piece: 200),
        GenericFood("Рис варёный", ["рис"], p: 2.7, f: 0.3, c: 28, kcal: 130, nova: .unprocessed, piece: 200),
        GenericFood("Овсянка на воде", ["овсянк", "каш"], p: 3, f: 1.7, c: 15, kcal: 88, nova: .unprocessed, piece: 250),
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
        GenericFood("Яйцо", ["яйц", "яиц", "яичк", "яичниц"], p: 12.7, f: 10.9, c: 0.7, kcal: 155, nova: .unprocessed, piece: 55),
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
        GenericFood("Апельсин", ["апельсин"], p: 0.9, f: 0.1, c: 12, kcal: 47, nova: .unprocessed, piece: 150),
        GenericFood("Груша", ["груш"], p: 0.4, f: 0.3, c: 15, kcal: 57, nova: .unprocessed, piece: 170),
        GenericFood("Ягоды", ["ягод"], p: 0.8, f: 0.4, c: 9, kcal: 45, nova: .unprocessed, piece: 100),
        GenericFood("Орехи", ["орех", "кешью", "фундук"], p: 18, f: 55, c: 14, kcal: 610, nova: .unprocessed, piece: 30),
        GenericFood("Сухофрукты", ["сухофрукт", "курага", "кураги", "чернослив"], p: 2.5, f: 0.5, c: 66, kcal: 280, nova: .unprocessed, piece: 30),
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
        GenericFood("Печенье", ["печенье", "печенья", "печенек", "печеньк"], p: 7, f: 18, c: 68, kcal: 460, nova: .ultraProcessed, piece: 15),
        GenericFood("Торт", ["торт", "пирожн"], p: 5, f: 20, c: 50, kcal: 400, nova: .ultraProcessed, piece: 100),
        GenericFood("Мороженое", ["морожен", "пломбир"], p: 3.5, f: 12, c: 22, kcal: 210, nova: .ultraProcessed, piece: 80),
        GenericFood("Чипсы", ["чипс"], p: 6, f: 34, c: 53, kcal: 536, nova: .ultraProcessed, piece: 30),
        GenericFood("Протеиновый батончик", ["батончик"], p: 20, f: 10, c: 40, kcal: 350, nova: .ultraProcessed, piece: 50),
        // Напитки (на 100 мл)
        GenericFood("Кофе с молоком", ["капучино", "латте", "кофе", "молок"], p: 1.6, f: 1.5, c: 2.4, kcal: 30, nova: .processed, piece: 250),
        GenericFood("Сок фруктовый", ["сок"], p: 0.5, f: 0.1, c: 10, kcal: 45, nova: .processed, piece: 250),
        GenericFood("Газировка сладкая", ["кола", "газировк", "лимонад", "пепси", "спрайт", "фанта"], p: 0, f: 0, c: 10.6, kcal: 42, nova: .ultraProcessed, piece: 330),
        GenericFood("Пиво", ["пив"], p: 0.5, f: 0, c: 3.6, kcal: 43, nova: .ultraProcessed, piece: 500),
    ]

    /// Ещё частые продукты: ягоды, части яиц, бобовые, соусы, напитки, готовые блюда.
    private static let more: [GenericFood] = [
        GenericFood("Овсяные хлопья", ["овсян", "геркулес", "хлопь", "мюсли"], p: 12, f: 6, c: 60, kcal: 360, nova: .unprocessed, piece: 50),
        GenericFood("Гранола", ["гранол"], p: 10, f: 15, c: 60, kcal: 440, nova: .ultraProcessed, piece: 50),
        GenericFood("Желток", ["желт"], p: 16, f: 27, c: 0.6, kcal: 320, nova: .unprocessed, piece: 17),
        GenericFood("Яичный белок", ["белк", "белок"], p: 11, f: 0.2, c: 0.7, kcal: 52, nova: .unprocessed, piece: 33),
        GenericFood("Омлет", ["омлет"], p: 10, f: 12, c: 2, kcal: 155, nova: .processed, piece: 150),
        GenericFood("Клюква", ["клюкв"], p: 0.5, f: 0.2, c: 6.8, kcal: 28, nova: .unprocessed, piece: 30),
        GenericFood("Клюква сушёная", ["сушен клюкв"], p: 0.1, f: 1.4, c: 82, kcal: 308, nova: .processed, piece: 20),
        GenericFood("Черника", ["черник", "голубик"], p: 0.7, f: 0.3, c: 14, kcal: 57, nova: .unprocessed, piece: 100),
        GenericFood("Клубника", ["клубник", "землян"], p: 0.7, f: 0.3, c: 7.7, kcal: 33, nova: .unprocessed, piece: 100),
        GenericFood("Малина", ["малин"], p: 1.2, f: 0.7, c: 12, kcal: 52, nova: .unprocessed, piece: 100),
        GenericFood("Виноград", ["виноград"], p: 0.7, f: 0.2, c: 17, kcal: 69, nova: .unprocessed, piece: 150),
        GenericFood("Арбуз", ["арбуз"], p: 0.6, f: 0.2, c: 7.6, kcal: 30, nova: .unprocessed, piece: 300),
        GenericFood("Дыня", ["дын"], p: 0.8, f: 0.2, c: 8, kcal: 34, nova: .unprocessed, piece: 250),
        GenericFood("Персик", ["персик", "нектарин"], p: 0.9, f: 0.3, c: 10, kcal: 39, nova: .unprocessed, piece: 150),
        GenericFood("Киви", ["киви"], p: 1.1, f: 0.5, c: 15, kcal: 61, nova: .unprocessed, piece: 75),
        GenericFood("Манго", ["манго"], p: 0.8, f: 0.4, c: 15, kcal: 60, nova: .unprocessed, piece: 200),
        GenericFood("Ананас", ["ананас"], p: 0.5, f: 0.1, c: 13, kcal: 50, nova: .unprocessed, piece: 150),
        GenericFood("Хурма", ["хурм"], p: 0.6, f: 0.2, c: 19, kcal: 70, nova: .unprocessed, piece: 180),
        GenericFood("Гранат", ["гранат"], p: 1.7, f: 1.2, c: 19, kcal: 83, nova: .unprocessed, piece: 200),
        GenericFood("Слива", ["слив"], p: 0.7, f: 0.3, c: 11, kcal: 46, nova: .unprocessed, piece: 30),
        GenericFood("Вишня", ["вишн", "черешн"], p: 1, f: 0.3, c: 12, kcal: 50, nova: .unprocessed, piece: 100),
        GenericFood("Абрикос", ["абрикос"], p: 1.4, f: 0.4, c: 11, kcal: 48, nova: .unprocessed, piece: 35),
        GenericFood("Мандарин", ["мандарин"], p: 0.8, f: 0.3, c: 13, kcal: 53, nova: .unprocessed, piece: 80),
        GenericFood("Финики", ["финик"], p: 2.5, f: 0.4, c: 75, kcal: 282, nova: .unprocessed, piece: 8),
        GenericFood("Изюм", ["изюм"], p: 3, f: 0.5, c: 79, kcal: 299, nova: .unprocessed, piece: 30),
        GenericFood("Миндаль", ["миндал"], p: 21, f: 50, c: 22, kcal: 579, nova: .unprocessed, piece: 30),
        GenericFood("Грецкий орех", ["грецк"], p: 15, f: 65, c: 14, kcal: 654, nova: .unprocessed, piece: 30),
        GenericFood("Арахис", ["арахис"], p: 26, f: 49, c: 16, kcal: 567, nova: .unprocessed, piece: 30),
        GenericFood("Арахисовая паста", ["арахисов паст", "паста арахис"], p: 25, f: 50, c: 20, kcal: 588, nova: .processed, piece: 20),
        GenericFood("Семечки", ["семечк", "семена", "чиа", "льнян"], p: 20, f: 50, c: 20, kcal: 580, nova: .unprocessed, piece: 20),
        // Овощи, бобовые, грибы
        GenericFood("Капуста", ["капуст"], p: 1.3, f: 0.1, c: 5.8, kcal: 25, nova: .unprocessed, piece: 100),
        GenericFood("Перец болгарский", ["перец", "перц"], p: 1, f: 0.3, c: 6, kcal: 26, nova: .unprocessed, piece: 150),
        GenericFood("Лук", ["лук"], p: 1.1, f: 0.1, c: 9, kcal: 40, nova: .unprocessed, piece: 80),
        GenericFood("Кабачок", ["кабач", "цукини"], p: 1.2, f: 0.3, c: 3.1, kcal: 17, nova: .unprocessed, piece: 200),
        GenericFood("Баклажан", ["баклажан"], p: 1, f: 0.2, c: 6, kcal: 25, nova: .unprocessed, piece: 200),
        GenericFood("Тыква", ["тыкв"], p: 1, f: 0.1, c: 6.5, kcal: 26, nova: .unprocessed, piece: 150),
        GenericFood("Свёкла", ["свекл", "свекол"], p: 1.6, f: 0.2, c: 10, kcal: 43, nova: .unprocessed, piece: 100),
        GenericFood("Шпинат", ["шпинат", "руккол", "зелен"], p: 2.9, f: 0.4, c: 3.6, kcal: 23, nova: .unprocessed, piece: 50),
        GenericFood("Кукуруза", ["кукуруз"], p: 3.3, f: 1.4, c: 19, kcal: 96, nova: .unprocessed, piece: 100),
        GenericFood("Грибы", ["гриб", "шампиньон"], p: 3.1, f: 0.3, c: 3.3, kcal: 22, nova: .unprocessed, piece: 100),
        GenericFood("Фасоль варёная", ["фасол"], p: 8.7, f: 0.5, c: 23, kcal: 127, nova: .unprocessed, piece: 150),
        GenericFood("Чечевица варёная", ["чечевиц"], p: 9, f: 0.4, c: 20, kcal: 116, nova: .unprocessed, piece: 150),
        GenericFood("Нут варёный", ["нут"], p: 8.9, f: 2.6, c: 27, kcal: 164, nova: .unprocessed, piece: 150),
        GenericFood("Хумус", ["хумус"], p: 8, f: 10, c: 14, kcal: 177, nova: .processed, piece: 50),
        GenericFood("Тофу", ["тофу"], p: 8, f: 4.8, c: 1.9, kcal: 76, nova: .processed, piece: 100),
        // Мясо, рыба, молочное
        GenericFood("Ветчина", ["ветчин"], p: 18, f: 10, c: 1, kcal: 165, nova: .ultraProcessed, piece: 30),
        GenericFood("Сало", ["сало"], p: 2.4, f: 89, c: 0, kcal: 797, nova: .processed, piece: 20),
        GenericFood("Шашлык", ["шашлык"], p: 22, f: 18, c: 0, kcal: 250, nova: .processed, piece: 200),
        GenericFood("Печень", ["печень", "печени", "печенк"], p: 20, f: 6, c: 1, kcal: 140, nova: .unprocessed, piece: 150),
        GenericFood("Сельдь", ["сельд", "селедк"], p: 18, f: 15, c: 0, kcal: 217, nova: .processed, piece: 80),
        GenericFood("Крабовые палочки", ["крабов"], p: 6, f: 1, c: 10, kcal: 73, nova: .ultraProcessed, piece: 100),
        GenericFood("Ряженка", ["ряженк"], p: 2.8, f: 4, c: 4.2, kcal: 67, nova: .unprocessed, piece: 250),
        GenericFood("Сливки 10%", ["сливк"], p: 3, f: 10, c: 4, kcal: 118, nova: .processed, piece: 20),
        GenericFood("Моцарелла", ["моцарел"], p: 22, f: 22, c: 2, kcal: 280, nova: .processed, piece: 30),
        GenericFood("Фета", ["фет", "брынз"], p: 14, f: 21, c: 4, kcal: 264, nova: .processed, piece: 30),
        GenericFood("Сырок глазированный", ["сырок", "сырк"], p: 8, f: 25, c: 30, kcal: 400, nova: .ultraProcessed, piece: 45),
        GenericFood("Протеин (порошок)", ["протеин", "изолят"], p: 75, f: 5, c: 8, kcal: 380, nova: .ultraProcessed, piece: 30),
        // Соусы, сладкое, хлеб
        GenericFood("Мёд", ["мед"], p: 0.3, f: 0, c: 82, kcal: 304, nova: .culinaryIngredient, piece: 15),
        GenericFood("Сахар", ["сахар"], p: 0, f: 0, c: 100, kcal: 400, nova: .culinaryIngredient, piece: 5),
        GenericFood("Масло растительное", ["оливков", "подсолнечн", "растительн масл", "масло"], p: 0, f: 100, c: 0, kcal: 900, nova: .culinaryIngredient, piece: 10),
        GenericFood("Майонез", ["майонез"], p: 1, f: 67, c: 3, kcal: 630, nova: .ultraProcessed, piece: 15),
        GenericFood("Кетчуп", ["кетчуп"], p: 1.5, f: 0.2, c: 25, kcal: 100, nova: .ultraProcessed, piece: 15),
        GenericFood("Варенье", ["варень", "джем", "повидл"], p: 0.4, f: 0.1, c: 65, kcal: 260, nova: .processed, piece: 20),
        GenericFood("Сгущёнка", ["сгущ"], p: 7, f: 8.5, c: 56, kcal: 320, nova: .ultraProcessed, piece: 20),
        GenericFood("Зефир", ["зефир", "пастил", "маршмел"], p: 0.8, f: 0.1, c: 80, kcal: 320, nova: .ultraProcessed, piece: 30),
        GenericFood("Мармелад", ["мармелад"], p: 0.1, f: 0.1, c: 80, kcal: 320, nova: .ultraProcessed, piece: 30),
        GenericFood("Конфеты", ["конфет"], p: 4, f: 25, c: 65, kcal: 500, nova: .ultraProcessed, piece: 15),
        GenericFood("Круассан", ["круассан"], p: 8, f: 21, c: 46, kcal: 406, nova: .ultraProcessed, piece: 60),
        GenericFood("Пончик", ["пончик"], p: 6, f: 22, c: 50, kcal: 420, nova: .ultraProcessed, piece: 70),
        GenericFood("Хлебцы", ["хлебц"], p: 10, f: 3, c: 70, kcal: 360, nova: .processed, piece: 10),
        GenericFood("Тост", ["тост"], p: 9, f: 4, c: 50, kcal: 280, nova: .ultraProcessed, piece: 30),
        GenericFood("Сэндвич", ["сэндвич", "бутерброд"], p: 11, f: 11, c: 28, kcal: 250, nova: .processed, piece: 150),
        // Готовые блюда
        GenericFood("Плов", ["плов"], p: 7, f: 9, c: 22, kcal: 195, nova: .processed, piece: 300),
        GenericFood("Вареники", ["вареник"], p: 6, f: 4, c: 32, kcal: 190, nova: .processed, piece: 20),
        GenericFood("Голубцы", ["голубц"], p: 6, f: 7, c: 7, kcal: 115, nova: .processed, piece: 150),
        GenericFood("Винегрет", ["винегрет"], p: 1.6, f: 4.6, c: 7.7, kcal: 76, nova: .processed, piece: 200),
        GenericFood("Салат оливье", ["оливье"], p: 5, f: 15, c: 7, kcal: 190, nova: .processed, piece: 200),
        GenericFood("Салат Цезарь", ["цезар"], p: 9, f: 12, c: 7, kcal: 170, nova: .processed, piece: 250),
        GenericFood("Роллы", ["ролл", "суши"], p: 6, f: 4, c: 28, kcal: 170, nova: .processed, piece: 30),
        GenericFood("Лапша быстрого приготовления", ["дошир", "роллтон", "бомж"], p: 10, f: 20, c: 60, kcal: 450, nova: .ultraProcessed, piece: 90),
        GenericFood("Лапша", ["лапш"], p: 5, f: 1, c: 28, kcal: 140, nova: .processed, piece: 200),
        GenericFood("Щи", ["щи", "щей"], p: 1.5, f: 2, c: 4, kcal: 40, nova: .processed, piece: 300),
        GenericFood("Солянка", ["солянк"], p: 5, f: 6, c: 3, kcal: 85, nova: .processed, piece: 300),
        GenericFood("Хот-дог", ["хот дог", "хотдог"], p: 10, f: 14, c: 25, kcal: 270, nova: .ultraProcessed, piece: 150),
        GenericFood("Наггетсы", ["наггетс"], p: 15, f: 18, c: 16, kcal: 290, nova: .ultraProcessed, piece: 100),
        // Напитки (на 100 мл)
        GenericFood("Кофе чёрный", ["эспрессо", "американо", "черн кофе"], p: 0.1, f: 0, c: 0, kcal: 2, nova: .unprocessed, piece: 200),
        GenericFood("Чай", ["чай", "чая"], p: 0, f: 0, c: 0, kcal: 1, nova: .unprocessed, piece: 250),
        GenericFood("Какао", ["какао"], p: 3.5, f: 3.5, c: 10, kcal: 85, nova: .processed, piece: 250),
        GenericFood("Морс", ["морс", "компот"], p: 0.1, f: 0, c: 10, kcal: 41, nova: .processed, piece: 250),
        GenericFood("Квас", ["квас"], p: 0.2, f: 0, c: 5, kcal: 27, nova: .processed, piece: 500),
        GenericFood("Энергетик", ["энергетик", "редбул"], p: 0, f: 0, c: 11, kcal: 45, nova: .ultraProcessed, piece: 450),
        GenericFood("Вино", ["вино", "вина", "вином"], p: 0.1, f: 0, c: 2.6, kcal: 83, nova: .processed, piece: 150),
        GenericFood("Водка", ["водк"], p: 0, f: 0, c: 0, kcal: 231, nova: .ultraProcessed, piece: 50),
        GenericFood("Смузи", ["смузи"], p: 1, f: 0.5, c: 13, kcal: 60, nova: .processed, piece: 300),
        GenericFood("Вода", ["вод"], p: 0, f: 0, c: 0, kcal: 0, nova: .unprocessed, piece: 250),
    ]

    struct Match: Equatable {
        var food: GenericFood
        /// 1 — уверенное совпадение основы, меньше — нашли с опечаткой или по части слов.
        var confidence: Double
    }

    /// Ищет продукт по фразе. Побеждает продукт с наибольшей суммой совпавших основ,
    /// чтобы «картофель фри» нашёл фри, а не варёный картофель, а «сырники» — не сыр.
    /// Основа из нескольких слов («сушен клюкв») засчитывается, только если совпали все её слова.
    /// Если точных совпадений нет — нечёткий поиск: допускаем одну опечатку распознавания
    /// («клюкфы», «авсянки»).
    static func search(_ phrase: String) -> Match? {
        let words = normalizedWords(phrase)
        guard !words.isEmpty else { return nil }

        var best: (food: GenericFood, score: Double)?
        for food in all {
            let score = score(food, words: words, fuzzy: false)
            if score > (best?.score ?? 0) { best = (food, score) }
        }
        if let best { return Match(food: best.food, confidence: 1) }

        for food in all {
            let score = score(food, words: words, fuzzy: true)
            if score > (best?.score ?? 0) { best = (food, score) }
        }
        return best.map { Match(food: $0.food, confidence: 0.6) }
    }

    static func match(_ phrase: String) -> GenericFood? {
        search(phrase)?.food
    }

    private static func normalizedWords(_ phrase: String) -> [String] {
        phrase.lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
    }

    private static func score(_ food: GenericFood, words: [String], fuzzy: Bool) -> Double {
        var total = 0.0
        for stem in food.stems {
            let parts = stem.replacingOccurrences(of: "ё", with: "е").split(separator: " ").map(String.init)
            // Совпадение по началу слова, чтобы «рис» не находился в «барбарис».
            let matched = parts.allSatisfy { part in
                words.contains { word in
                    if word.hasPrefix(part) { return true }
                    guard fuzzy, part.count >= 5, word.count >= part.count else { return false }
                    return editDistance(String(word.prefix(part.count)), part) <= 1
                }
            }
            if matched {
                // Основа «щи» должна совпадать со словом целиком, а не с началом «щипцы».
                if parts.count == 1, parts[0].count <= 2, !words.contains(parts[0]) { continue }
                total = max(total, 0) + Double(parts.reduce(0) { $0 + $1.count })
            }
        }
        return total
    }

    static func editDistance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        var previous = Array(0...b.count)
        for i in 1...max(a.count, 1) where !a.isEmpty {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...max(b.count, 1) where !b.isEmpty {
                current[j] = a[i - 1] == b[j - 1]
                    ? previous[j - 1]
                    : min(previous[j - 1], previous[j], current[j - 1]) + 1
            }
            previous = current
        }
        return a.isEmpty ? b.count : previous[b.count]
    }
}
