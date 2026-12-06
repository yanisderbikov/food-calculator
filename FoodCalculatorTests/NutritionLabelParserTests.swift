import CoreGraphics
import Testing
@testable import FoodCalculator

struct NutritionLabelParserTests {
    @Test func russianParagraphPer100g() {
        let text = """
            Состав: молоко нормализованное, растительный жир, эмульгатор Е471.
            Пищевая ценность в 100 г продукта: белки 3,0 г, жиры 3,2 г,
            углеводы 4,7 г. Энергетическая ценность 60 ккал/251 кДж.
            Масса нетто 900 г
            """
        let result = NutritionLabelParser.parse(text)
        #expect(result == LabelNutrition(basis: .per100g, portionWeight: nil, protein: 3, fat: 3.2, carbs: 4.7, kcal: 60))
    }

    @Test func drinkPer100ml() {
        let text = "Пищевая ценность на 100 мл: белки 0 г, жиры 0 г, углеводы 10,6 г. Энергетическая ценность 180 кДж / 42 ккал"
        let result = NutritionLabelParser.parse(text)
        #expect(result.basis == .per100ml)
        #expect(result.protein == 0)
        #expect(result.fat == 0)
        #expect(result.carbs == 10.6)
        #expect(result.kcal == 42)
    }

    @Test func tableWithTwoColumnsTakesFirst() {
        // Так строки собирает LabelTextRecognizer из ячеек таблицы.
        let text = """
            Пищевая ценность  100 г  Порция 30 г
            Энергетическая ценность  1590 кДж / 380 ккал  477 кДж / 114 ккал
            Жиры  12 г  3,6 г
            в т.ч. насыщенные жиры  5,5 г  1,7 г
            Углеводы  60 г  18 г
            в т.ч. сахара  25 г  7,5 г
            Белки  6,5 г  2 г
            """
        let result = NutritionLabelParser.parse(text)
        #expect(result == LabelNutrition(basis: .per100g, portionWeight: 30, protein: 6.5, fat: 12, carbs: 60, kcal: 380))
    }

    @Test func englishPerServingLabel() {
        let text = """
            Nutrition Facts
            Serving size 1 cup (228g)
            Calories 250
            Calories from Fat 110
            Total Fat 12g 18%
            Saturated Fat 3g 15%
            Total Carbohydrate 31g 10%
            Protein 5g
            """
        let result = NutritionLabelParser.parse(text)
        #expect(result == LabelNutrition(basis: .portion, portionWeight: 228, protein: 5, fat: 12, carbs: 31, kcal: 250))
    }

    @Test func onlyKilojoulesAreConvertedToKcal() {
        let text = "Average values per 100 g: Energy 1046 kJ, Fat 10 g, Carbohydrate 30 g, Protein 8 g"
        let result = NutritionLabelParser.parse(text)
        #expect(result.kcal == 250)
        #expect(result.fat == 10)
        #expect(result.carbs == 30)
        #expect(result.protein == 8)
    }

    @Test func ocrZeroReadAsLetterO() {
        let result = NutritionLabelParser.parse("на 100 г: белки о,5 г, жиры О,1 г, углеводы 20 г")
        #expect(result.protein == 0.5)
        #expect(result.fat == 0.1)
    }

    @Test func netWeightIsNotBasis() {
        let result = NutritionLabelParser.parse("Масса нетто 100 г. На порцию 25 г: белки 2 г, жиры 1 г, углеводы 15 г")
        #expect(result.basis == .portion)
        #expect(result.portionWeight == 25)
    }

    @Test func missingMacroDoesNotStealNeighbourValue() {
        let result = NutritionLabelParser.parse("на 100 г: белки, жиры 5 г, углеводы 20 г")
        #expect(result.protein == nil)
        #expect(result.fat == 5)
        #expect(!result.hasAllMacros)
    }

    @Test func impossiblePer100gValuesAreDropped() {
        let result = NutritionLabelParser.parse("в 100 г: белки 32 г, жиры 320 г, углеводы 47 г")
        #expect(result.fat == nil)
        #expect(result.protein == 32)
    }

    @Test func nothingFound() {
        #expect(NutritionLabelParser.parse("Хранить при температуре от +2 до +6 °C").isEmpty)
    }

    @Test func fillingKeepsFoundValues() {
        let parsed = LabelNutrition(basis: nil, portionWeight: nil, protein: 3, fat: nil, carbs: 4, kcal: nil)
        let ai = LabelNutrition(basis: .per100g, portionWeight: nil, protein: 99, fat: 2, carbs: 99, kcal: 50)
        #expect(parsed.filling(from: ai) == LabelNutrition(basis: .per100g, portionWeight: nil, protein: 3, fat: 2, carbs: 4, kcal: 50))
    }

    @Test func basisFactor() {
        #expect(NutritionBasis.per100g.factorPer100g(portionWeight: nil) == 1)
        #expect(NutritionBasis.per100ml.factorPer100g(portionWeight: 250) == 1)
        #expect(NutritionBasis.portion.factorPer100g(portionWeight: 25) == 4)
        #expect(NutritionBasis.portion.factorPer100g(portionWeight: nil) == nil)
        #expect(NutritionBasis.portion.factorPer100g(portionWeight: 0) == nil)
    }

    @Test func recognizedBoxesAreGroupedIntoRows() {
        let boxes = [
            RecognizedTextBox(text: "3,0 г", box: CGRect(x: 0.6, y: 0.50, width: 0.1, height: 0.04)),
            RecognizedTextBox(text: "Белки", box: CGRect(x: 0.1, y: 0.51, width: 0.2, height: 0.04)),
            RecognizedTextBox(text: "Жиры", box: CGRect(x: 0.1, y: 0.40, width: 0.2, height: 0.04)),
            RecognizedTextBox(text: "3,2 г", box: CGRect(x: 0.6, y: 0.395, width: 0.1, height: 0.04)),
        ]
        #expect(LabelTextRecognizer.rows(from: boxes) == ["Белки  3,0 г", "Жиры  3,2 г"])
    }
}
