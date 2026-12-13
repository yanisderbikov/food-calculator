import Foundation
import Testing
@testable import FoodCalculator

/// Слои разбора по отдельности и целиком: фраза → блоки → продукты → граммы.
struct MealPipelineTests {
    private struct Line: Equatable, CustomStringConvertible {
        var name: String
        var grams: Double
        var description: String { "\(name) \(Int(grams)) г" }
    }

    /// Весь офлайн-путь: парсер → встроенный справочник → проверка порций.
    private func meal(_ phrase: String) -> [Line] {
        guard case let .logFood(items) = VoiceMealParser.parse(phrase) else { return [] }
        return items.map { item in
            let food = GenericFoods.search(item.name)?.food
            return Line(name: food?.name ?? "?\(item.name)", grams: PortionSanity.grams(for: item, pieceGrams: food?.pieceGrams))
        }
    }

    @Test func phraseWithoutCommasFromRealUse() {
        // Ровно так фраза пришла из распознавания: без единой запятой.
        #expect(meal("100 гр овсянки 15 гр клюквы 1 маленькое яблоко 4 яйца и только 2 желтка") == [
            Line(name: "Овсянка на воде", grams: 100),
            Line(name: "Клюква", grams: 15),
            Line(name: "Яблоко", grams: 126),
            Line(name: "Яйцо", grams: 220),
            Line(name: "Желток", grams: 34),
        ])
    }

    @Test(arguments: [
        ("Я съел 200 г гречки и 150 г курицы", ["Гречка варёная 200 г", "Куриная грудка 150 г"]),
        ("гречка 200 грамм курица 150", ["Гречка варёная 200 г", "Куриная грудка 150 г"]),
        ("яйца 3 штуки и кофе с молоком", ["Яйцо 165 г", "Кофе с молоком 250 г"]),
        ("большой банан", ["Банан 168 г"]),
        ("полстакана кефира", ["Кефир 2,5% 125 г"]),
        ("пол-литра молока", ["Молоко 2,5% 500 г"]),
        ("две ложки меда", ["Мёд 30 г"]),
        ("творог 180 и горсть орехов", ["Творог 5% 180 г", "Орехи 30 г"]),
        ("сто пятьдесят грамм риса с курицей", ["Рис варёный 150 г", "Куриная грудка 150 г"]),
        ("овсяные хлопья 50 г с черникой", ["Овсяные хлопья 50 г", "Черника 100 г"]),
        ("2 белка", ["Яичный белок 66 г"]),
        ("1,5 кг арбуза", ["Арбуз 1500 г"]),
        ("гречка 200 г 2 яйца", ["Гречка варёная 200 г", "Яйцо 110 г"]),
        ("винегрет", ["Винегрет 200 г"]),
    ] as [(String, [String])])
    func realPhrases(_ phrase: String, _ expected: [String]) {
        #expect(meal(phrase).map(\.description) == expected, "\(phrase)")
    }

    @Test func segmentsByQuantityWhenThereAreNoSeparators() {
        let blocks = VoiceMealParser.segment(VoiceMealParser.tokenize("100 г риса 50 г сыра 2 яйца"))
        #expect(blocks.count == 3)
    }

    @Test func quantityAfterNameBelongsToThatName() {
        guard case let .logFood(items) = VoiceMealParser.parse("банан 2 штуки") else {
            Issue.record("не разобрали")
            return
        }
        #expect(items == [ParsedFoodItem(name: "банан", grams: nil, count: 2)])
    }

    @Test func sideDishIsSeparateButAddonIsNot() {
        guard case let .logFood(a) = VoiceMealParser.parse("гречка с курицей"),
              case let .logFood(b) = VoiceMealParser.parse("чай с сахаром") else {
            Issue.record("не разобрали")
            return
        }
        #expect(a.map(\.name) == ["гречка", "курицей"])
        #expect(b.map(\.name) == ["чай с сахаром"])
    }

    @Test func fuzzySearchForgivesOneTypo() {
        #expect(GenericFoods.search("клюкфы")?.food.name == "Клюква")
        #expect(GenericFoods.search("авсянки")?.food.name == "Овсянка на воде")
        #expect(GenericFoods.search("клюкфы")?.confidence == 0.6)
        #expect(GenericFoods.search("клюквы")?.confidence == 1)
    }

    @Test func doesNotConfuseSimilarFoods() {
        #expect(GenericFoods.search("печень")?.food.name == "Печень")
        #expect(GenericFoods.search("печенье")?.food.name == "Печенье")
        #expect(GenericFoods.search("сливы")?.food.name == "Слива")
        #expect(GenericFoods.search("сливки")?.food.name == "Сливки 10%")
        #expect(GenericFoods.search("сливочное масло")?.food.name == "Сливочное масло")
        #expect(GenericFoods.search("винегрет")?.food.name != "Вино")
        #expect(GenericFoods.search("сушеная клюква")?.food.name == "Клюква сушёная")
    }

    @Test func ownProductsMatchAcrossCases() {
        #expect(FoodResolver.stems("овсянки") == ["овсянк"])
        #expect(FoodResolver.stems("яйца") == ["яйц"])
    }
}
