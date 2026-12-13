import Foundation
import Testing
@testable import FoodCalculator

/// Проверки на адекватность: фраза → позиции → граммы как в дневнике.
/// Фразы — в том виде, как их реально выдаёт распознавание речи (с опечатками в единицах).
struct PortionSanityTests {
    /// Полный путь без БД и ИИ: парсер → встроенный справочник → граммы.
    private func grams(_ phrase: String) -> [(name: String, grams: Double)] {
        guard case let .logFood(items) = VoiceMealParser.parse(phrase) else { return [] }
        return items.map { item in
            let food = GenericFoods.match(item.name)
            return (food?.name ?? item.name, PortionSanity.grams(for: item, pieceGrams: food?.pieceGrams))
        }
    }

    @Test(arguments: [
        "100 грамм овсянки",
        "100грамм овсянки",
        "100 грам овсянки",
        "100 гр овсянки",
        "100 гр. овсянки",
        "100 г овсянки",
        "100г. овсянки",
        "сто грамм овсянки",
        "Съел 100 граммов овсянки.",
        "100 овсянки",
    ])
    func hundredGramsOfOatmealIsAlwaysHundredGrams(_ phrase: String) {
        let result = grams(phrase)
        #expect(result.count == 1, "\(phrase) → \(result)")
        #expect(result.first?.name == "Овсянка на воде", "\(phrase) → \(result)")
        #expect(result.first?.grams == 100, "\(phrase) → \(result)")
    }

    @Test(arguments: [
        ("200 г гречки с курицей", [200.0, 150]),
        ("два яйца", [110]),
        ("1,5 кг арбуза", [1500]),
        ("полтора литра кефира", [1500]),
        ("стакан молока", [250]),
        ("2 стакана кефира", [500]),
        ("банан и яблоко", [120, 180]),
        ("пол банана", [60]),
        ("три куска пиццы", [150]),
        ("0,5 л пива", [500]),
        ("кофе", [250]),
    ] as [(String, [Double])])
    func typicalPhrasesGiveExpectedGrams(_ phrase: String, _ expected: [Double]) {
        #expect(grams(phrase).map(\.grams) == expected, "\(phrase) → \(grams(phrase))")
    }

    /// Никакая фраза не должна давать нулевую, отрицательную или гигантскую порцию.
    @Test(arguments: [
        "100 грамм овсянки", "500 печенья", "1000 гречки", "25 кг овсянки", "100 яиц", "999999 грамм риса",
        "0 грамм сыра", "миллион бананов", "сто пятьдесят грамм творога", "двести мл сока",
        "3 л газировки", "пятьсот грамм пельменей", "20 штук пельменей", "тарелка борща",
    ])
    func everyPortionIsReasonable(_ phrase: String) {
        let result = grams(phrase)
        #expect(!result.isEmpty, "\(phrase) не разобрали")
        for item in result {
            #expect(item.grams >= 1 && item.grams <= PortionSanity.maxGrams, "\(phrase) → \(item)")
        }
    }

    @Test func manyPiecesAreTreatedAsGrams() {
        #expect(PortionSanity.grams(for: ParsedFoodItem(name: "овсянки", grams: nil, count: 100), pieceGrams: 250) == 100)
        #expect(PortionSanity.grams(for: ParsedFoodItem(name: "пельменей", grams: nil, count: 12), pieceGrams: 12) == 144)
    }

    @Test func unitSpellings() {
        for unit in ["г", "гр", "грам", "грамм", "грамма", "граммов", "g", "gr", "мл", "ml", "г."] {
            #expect(VoiceMealParser.unitInGrams(unit) == 1, "\(unit)")
        }
        for unit in ["кг", "килограмм", "кило", "л", "литр", "литра", "литров"] {
            #expect(VoiceMealParser.unitInGrams(unit) == 1000, "\(unit)")
        }
        for word in ["гречки", "груша", "лаваш", "гранола"] {
            #expect(VoiceMealParser.unitInGrams(word) == nil, "\(word)")
        }
    }
}
