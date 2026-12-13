import Foundation
import Testing
@testable import FoodCalculator

struct VoiceMealParserTests {
    @Test func parsesGramsAndSplitsSideDish() {
        let intent = VoiceMealParser.parse("Съел 200 грамм гречки с курицей 150 г")
        guard case let .logFood(items) = intent else {
            Issue.record("ожидали запись еды, получили \(intent)")
            return
        }
        #expect(items.count == 2)
        #expect(items[0] == ParsedFoodItem(name: "гречки", grams: 200, count: nil))
        #expect(items[1] == ParsedFoodItem(name: "курицей", grams: 150, count: nil))
    }

    @Test func parsesCountsWordsAndGluedUnits() {
        guard case let .logFood(items) = VoiceMealParser.parse("два яйца, 30г сыра и банан") else {
            Issue.record("ожидали запись еды")
            return
        }
        #expect(items == [
            ParsedFoodItem(name: "яйца", grams: nil, count: 2),
            ParsedFoodItem(name: "сыра", grams: 30, count: nil),
            ParsedFoodItem(name: "банан", grams: nil, count: nil),
        ])
    }

    @Test func parsesCompoundNumberWordsAndHouseholdUnits() {
        guard case let .logFood(items) = VoiceMealParser.parse("сто пятьдесят грамм творога и стакан кефира") else {
            Issue.record("ожидали запись еды")
            return
        }
        #expect(items.first?.grams == 150)
        #expect(items.last == ParsedFoodItem(name: "кефира", grams: 250, count: nil))
    }

    @Test func recognizesQuestionsAndUndo() {
        #expect(VoiceMealParser.parse("Сколько я сегодня съел?") == .askSummary)
        #expect(VoiceMealParser.parse("как я питаюсь") == .askSummary)
        #expect(VoiceMealParser.parse("удали последнюю запись") == .undoLast)
        #expect(VoiceMealParser.parse("ну вот") == .unknown)
    }
}

struct GenericFoodsTests {
    @Test func matchesInflectedFormsAndPrefersLongerStem() {
        #expect(GenericFoods.match("гречки")?.name == "Гречка варёная")
        #expect(GenericFoods.match("курицей")?.name == "Куриная грудка")
        #expect(GenericFoods.match("картофель фри")?.name == "Картофель фри")
        #expect(GenericFoods.match("сырники")?.name == "Сырники")
        #expect(GenericFoods.match("барбарис") == nil)
    }
}

struct NovaClassifierTests {
    @Test func ultraProcessedByMarkersAndAdditives() {
        let result = NovaClassifier.classify(ingredients: "Сахар, пшеничная мука, растительный жир, эмульгатор (лецитин), ароматизатор, E 330")
        #expect(result?.group == .ultraProcessed)
        #expect(result?.additives == ["E330"])

        let colour = NovaClassifier.classify(ingredients: "вода, сахар, краситель Е150d")
        #expect(colour?.group == .ultraProcessed)
    }

    @Test func processedCulinaryAndUnprocessed() {
        #expect(NovaClassifier.classify(ingredients: "молоко нормализованное, соль, закваска")?.group == .processed)
        #expect(NovaClassifier.classify(ingredients: "сахар")?.group == .culinaryIngredient)
        #expect(NovaClassifier.classify(ingredients: "крупа гречневая ядрица")?.group == .unprocessed)
        #expect(NovaClassifier.classify(ingredients: "   ") == nil)
    }
}

struct FoodScoreTests {
    @Test func unprocessedScoresHigherThanUltraProcessed() {
        let buckwheat = FoodScore.evaluate(nova: .unprocessed, per100g: Nutrition(protein: 4.5, fat: 1.6, carbs: 25, kcal: 132))
        let chips = FoodScore.evaluate(nova: .ultraProcessed, nutriScore: "e", per100g: Nutrition(protein: 6, fat: 34, carbs: 53, kcal: 536), additivesCount: 3)
        #expect(buckwheat.value >= 75)
        #expect(buckwheat.grade == .excellent)
        #expect(chips.value < 25)
        #expect(chips.grade == .poor)
        #expect(chips.reasons.contains("Nutri-Score E"))
    }

    @Test func scoreIsClamped() {
        let best = FoodScore.evaluate(nova: .unprocessed, nutriScore: "a", per100g: .zero)
        #expect(best.value == 100)
    }
}

struct QualityAnalyticsTests {
    @Test func sharesScoresAndOffenders() {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let longAgo = calendar.date(byAdding: .day, value: -30, to: today)!

        let analytics = QualityAnalytics.make([
            .init(eatenAt: today, name: "Гречка", kcal: 300, nova: 1, score: 90),
            .init(eatenAt: today, name: "Чипсы", kcal: 100, nova: 4, score: 10),
            .init(eatenAt: yesterday, name: "Чипсы", kcal: 100, nova: 4, score: 10),
            .init(eatenAt: yesterday, name: "Обед", kcal: 100, nova: nil, score: nil),
            .init(eatenAt: longAgo, name: "Торт", kcal: 1000, nova: 4, score: 5),
        ], today: today, calendar: calendar)

        #expect(analytics.shareByNova[.unprocessed] == 0.5)
        #expect(abs(analytics.ultraShare - 200.0 / 600) < 0.0001)
        #expect(abs(analytics.unknownShare - 100.0 / 600) < 0.0001)
        // (300·90 + 100·10 + 100·10) / 500 = 58.
        #expect(analytics.averageScore == 58)
        #expect(analytics.days.count == 7)
        #expect(analytics.days.last?.score == 70)
        #expect(analytics.days.last?.ultraShare == 0.25)
        #expect(analytics.topUltraProcessed == [QualityAnalytics.Offender(name: "Чипсы", kcal: 200, times: 2)])
    }
}

struct FoodPhotoRecognizerTests {
    @Test func extractsIngredientsBlock() {
        let text = """
        Печенье «Утро»
        Состав: мука пшеничная, сахар, маргарин, ароматизатор ваниль.
        Пищевая ценность на 100 г: белки 7 г
        """
        let ingredients = FoodPhotoRecognizer.ingredientsText(in: text)
        #expect(ingredients == "мука пшеничная, сахар, маргарин, ароматизатор ваниль.")
    }
}

struct OpenFoodFactsDecodingTests {
    @Test func decodesProductWithStringNumbers() throws {
        let json = """
        {"status":1,"product":{"product_name":"Choco","product_name_ru":"Шоколад","brands":"Brand, Other",
        "nutriments":{"proteins_100g":"7.5","fat_100g":30,"carbohydrates_100g":55,"energy-kcal_100g":530},
        "nova_group":4,"nutriscore_grade":"e","additives_tags":["en:e322","en:e476"],"serving_quantity":"25"}}
        """
        let response = try JSONDecoder().decode(OpenFoodFactsClient.Response.self, from: Data(json.utf8))
        let candidate = try #require(response.product?.candidate(barcode: "4600000000000"))
        #expect(candidate.name == "Шоколад")
        #expect(candidate.brand == "Brand")
        #expect(candidate.per100g == Nutrition(protein: 7.5, fat: 30, carbs: 55, kcal: 530))
        #expect(candidate.nova == .ultraProcessed)
        #expect(candidate.nutriScore == "e")
        #expect(candidate.additives == ["E322", "E476"])
        #expect(candidate.grams == 25)
    }

    @Test func computesNovaFromIngredientsWhenMissing() throws {
        let json = """
        {"status":1,"product":{"product_name":"Kefir","nutriments":{"energy_100g":210},
        "ingredients_text_ru":"молоко нормализованное, закваска"}}
        """
        let response = try JSONDecoder().decode(OpenFoodFactsClient.Response.self, from: Data(json.utf8))
        let candidate = try #require(response.product?.candidate(barcode: "1"))
        #expect(candidate.nova == .unprocessed)
        #expect(abs(candidate.per100g.kcal - 210 / 4.184) < 0.01)
    }
}
