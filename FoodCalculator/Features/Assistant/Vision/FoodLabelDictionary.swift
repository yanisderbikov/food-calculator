import Foundation

/// Перевод меток встроенного классификатора Vision (`VNClassifyImageRequest`) в названия еды.
/// Не-еду (стол, тарелка, человек) пропускаем.
enum FoodLabelDictionary {
    static let names: [String: String] = [
        "apple": "яблоко", "banana": "банан", "orange": "апельсин", "citrus_fruit": "апельсин",
        "pear": "груша", "berry": "ягоды", "strawberry": "клубника", "blueberry": "черника",
        "raspberry": "малина", "grape": "виноград", "watermelon": "арбуз", "melon": "дыня",
        "pineapple": "ананас", "mango": "манго", "kiwi": "киви", "peach": "персик", "cherry": "вишня",
        "avocado": "авокадо", "tomato": "помидор", "cucumber": "огурец", "carrot": "морковь",
        "broccoli": "брокколи", "salad": "салат", "lettuce": "салат", "vegetable": "овощи",
        "potato": "картофель", "french_fries": "картофель фри", "fries": "картофель фри",
        "rice": "рис", "pasta": "макароны", "spaghetti": "спагетти", "noodle": "лапша", "noodles": "лапша",
        "ramen": "рамен", "bread": "хлеб", "baguette": "хлеб", "sandwich": "сэндвич", "toast": "тост",
        "croissant": "круассан", "bagel": "бублик", "pancake": "блины", "crepe": "блины", "waffle": "вафли",
        "pizza": "пицца", "hamburger": "бургер", "burger": "бургер", "hotdog": "хот-дог", "hot_dog": "хот-дог",
        "taco": "тако", "burrito": "буррито", "sushi": "суши", "dumpling": "пельмени",
        "soup": "суп", "stew": "рагу", "curry": "карри", "steak": "говядина", "meat": "мясо",
        "chicken": "курица", "poultry": "курица", "fried_chicken": "жареная курица",
        "sausage": "сосиски", "bacon": "бекон", "ham": "ветчина", "fish": "рыба", "salmon": "лосось",
        "shrimp": "креветки", "seafood": "морепродукты", "egg": "яйцо", "eggs": "яйцо", "omelet": "омлет",
        "cheese": "сыр", "yogurt": "йогурт", "milk": "молоко", "ice_cream": "мороженое",
        "cake": "торт", "cupcake": "кекс", "muffin": "маффин", "cookie": "печенье", "donut": "пончик",
        "doughnut": "пончик", "chocolate": "шоколад", "candy": "конфеты", "dessert": "десерт", "pie": "пирог",
        "popcorn": "попкорн", "chips": "чипсы", "nut": "орехи", "nuts": "орехи", "oatmeal": "овсянка",
        "porridge": "каша", "cereal": "хлопья", "granola": "гранола",
        "coffee": "кофе", "latte": "латте", "cappuccino": "капучино", "tea": "чай", "juice": "сок",
        "soda": "газировка", "beer": "пиво", "wine": "вино", "smoothie": "смузи",
    ]

    static func russianName(for identifier: String) -> String? {
        let key = identifier.lowercased()
        if let exact = names[key] { return exact }
        // Составные метки вида "fried_chicken", "chocolate_cake": берём последнее слово.
        if let last = key.split(separator: "_").last, let name = names[String(last)] { return name }
        return nil
    }
}
