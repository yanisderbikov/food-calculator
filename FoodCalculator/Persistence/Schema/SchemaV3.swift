import Foundation
import SwiftData

/// Версия 3 схемы БД.
///
/// Что изменилось относительно V2 (всё — новые необязательные поля, лёгкая миграция):
/// - `Product`: штрихкод, группа NOVA (степень обработки), Nutri-Score, состав, источник;
/// - `MealEntry`: группа NOVA, оценка продукта 0…100 и способ записи (голос, фото, вручную).
/// Остальные модели скопированы из V2 без изменений.
///
/// ⚠️ После релиза этот файл не редактируется. Любое изменение моделей —
/// это новый файл `SchemaV3.swift` и новая стадия в `FoodMigrationPlan`.
enum SchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Product.self, Recipe.self, RecipeIngredient.self, MealEntry.self, NutritionGoal.self]
    }

    /// Продукт из справочника. Все значения — на 100 г.
    @Model
    final class Product {
        var name: String
        var proteinPer100g: Double
        var fatPer100g: Double
        var carbsPer100g: Double
        var kcalPer100g: Double
        var createdAt: Date
        /// Штрихкод (EAN/UPC), если продукт найден по нему.
        var barcode: String?
        /// Степень обработки по NOVA: 1 — необработанный … 4 — ультраобработанный.
        var novaGroup: Int?
        /// Nutri-Score: "a"…"e".
        var nutriScore: String?
        /// Состав с упаковки.
        var ingredientsText: String?
        /// Откуда данные: manual, label, openFoodFacts, builtIn, aiEstimate.
        var source: String?

        @Relationship(deleteRule: .nullify, inverse: \RecipeIngredient.product)
        var usages: [RecipeIngredient] = []

        init(
            name: String,
            proteinPer100g: Double,
            fatPer100g: Double,
            carbsPer100g: Double,
            kcalPer100g: Double,
            createdAt: Date = .now
        ) {
            self.name = name
            self.proteinPer100g = proteinPer100g
            self.fatPer100g = fatPer100g
            self.carbsPer100g = carbsPer100g
            self.kcalPer100g = kcalPer100g
            self.createdAt = createdAt
        }
    }

    /// Рецепт пользователя: название + ингредиенты с граммовкой.
    @Model
    final class Recipe {
        var name: String
        var createdAt: Date

        @Relationship(deleteRule: .cascade, inverse: \RecipeIngredient.recipe)
        var ingredients: [RecipeIngredient] = []

        @Relationship(deleteRule: .nullify, inverse: \MealEntry.recipe)
        var meals: [MealEntry] = []

        init(name: String, createdAt: Date = .now) {
            self.name = name
            self.createdAt = createdAt
        }
    }

    /// Строка рецепта: «100 г риса».
    @Model
    final class RecipeIngredient {
        var grams: Double
        /// Порядок в рецепте (связи SwiftData не упорядочены).
        var position: Int
        var recipe: Recipe?
        var product: Product?

        init(product: Product, grams: Double, position: Int) {
            self.product = product
            self.grams = grams
            self.position = position
        }
    }

    /// Запись в дневнике: сколько граммов какого рецепта съедено.
    ///
    /// Хранит снимок названия и БЖУ на момент записи, чтобы правка рецепта
    /// не меняла историю за прошлые дни.
    @Model
    final class MealEntry {
        var eatenAt: Date
        var grams: Double
        var recipeName: String
        var protein: Double
        var fat: Double
        var carbs: Double
        var kcal: Double
        var recipe: Recipe?
        /// Степень обработки по NOVA (1…4), если известна.
        var novaGroup: Int?
        /// Оценка продукта 0…100 (см. `FoodScore`).
        var score: Int?
        /// Как записано: manual, voice, photo, barcode.
        var inputMethod: String?

        init(
            eatenAt: Date,
            grams: Double,
            recipeName: String,
            protein: Double,
            fat: Double,
            carbs: Double,
            kcal: Double,
            recipe: Recipe?
        ) {
            self.eatenAt = eatenAt
            self.grams = grams
            self.recipeName = recipeName
            self.protein = protein
            self.fat = fat
            self.carbs = carbs
            self.kcal = kcal
            self.recipe = recipe
        }
    }

    /// Цель на день. Действует с `effectiveFrom` до следующей записи —
    /// так прошлые дни сравниваются с той целью, что была тогда.
    /// `nil` в поле = цель по этому пункту не задана.
    @Model
    final class NutritionGoal {
        var effectiveFrom: Date
        var kcal: Double?
        var protein: Double?
        var fat: Double?
        var carbs: Double?

        init(effectiveFrom: Date, kcal: Double?, protein: Double?, fat: Double?, carbs: Double?) {
            self.effectiveFrom = effectiveFrom
            self.kcal = kcal
            self.protein = protein
            self.fat = fat
            self.carbs = carbs
        }
    }
}
