import Foundation
import SwiftData
import Testing
@testable import FoodCalculator

@MainActor
struct MigrationTests {
    @Test func currentSchemaIsLastInMigrationPlan() {
        let last = FoodMigrationPlan.schemas.last
        #expect(last.map { ObjectIdentifier($0) } == ObjectIdentifier(CurrentSchema.self))
        #expect(FoodMigrationPlan.stages.count == FoodMigrationPlan.schemas.count - 1)
    }

    @Test func onDiskStoreReopensThroughMigrationPlan() throws {
        let url = try temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        do {
            let context = ModelContext(try Database.makeContainer(url: url))
            context.insert(Product(name: "Рис", proteinPer100g: 7, fatPer100g: 1, carbsPer100g: 79, kcalPer100g: 344))
            try context.save()
        }

        let reopened = ModelContext(try Database.makeContainer(url: url))
        let products = try reopened.fetch(FetchDescriptor<Product>())
        #expect(products.map(\.name) == ["Рис"])
    }

    /// V1 → V2: данные V1 сохраняются, появляется пустая таблица целей.
    @Test func migratesV1StoreToV2() throws {
        let url = try temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        do {
            let schema = Schema(versionedSchema: SchemaV1.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let context = ModelContext(container)
            let rice = SchemaV1.Product(name: "Рис", proteinPer100g: 7, fatPer100g: 1, carbsPer100g: 79, kcalPer100g: 344)
            let lunch = SchemaV1.Recipe(name: "Обед")
            context.insert(rice)
            context.insert(lunch)
            lunch.ingredients = [SchemaV1.RecipeIngredient(product: rice, grams: 100, position: 0)]
            context.insert(SchemaV1.MealEntry(
                eatenAt: .now, grams: 100, recipeName: "Обед",
                protein: 7, fat: 1, carbs: 79, kcal: 344, recipe: lunch
            ))
            try context.save()
        }

        let context = ModelContext(try Database.makeContainer(url: url))
        let recipes = try context.fetch(FetchDescriptor<Recipe>())
        #expect(recipes.map(\.name) == ["Обед"])
        #expect(recipes.first?.ingredients.first?.product?.name == "Рис")
        #expect(try context.fetchCount(FetchDescriptor<MealEntry>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<NutritionGoal>()) == 0)

        context.insert(NutritionGoal(effectiveFrom: .now, kcal: 2000, protein: nil, fat: nil, carbs: nil))
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<NutritionGoal>()) == 1)
    }

    /// V2 → V3: данные V2 сохраняются, новые поля про обработку пустые.
    @Test func migratesV2StoreToV3() throws {
        let url = try temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        do {
            let schema = Schema(versionedSchema: SchemaV2.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let context = ModelContext(container)
            context.insert(SchemaV2.Product(name: "Рис", proteinPer100g: 7, fatPer100g: 1, carbsPer100g: 79, kcalPer100g: 344))
            context.insert(SchemaV2.MealEntry(
                eatenAt: .now, grams: 100, recipeName: "Обед",
                protein: 7, fat: 1, carbs: 79, kcal: 344, recipe: nil
            ))
            context.insert(SchemaV2.NutritionGoal(effectiveFrom: .now, kcal: 2000, protein: nil, fat: nil, carbs: nil))
            try context.save()
        }

        let context = ModelContext(try Database.makeContainer(url: url))
        let product = try #require(try context.fetch(FetchDescriptor<Product>()).first)
        #expect(product.name == "Рис")
        #expect(product.novaGroup == nil)
        #expect(product.barcode == nil)
        let entry = try #require(try context.fetch(FetchDescriptor<MealEntry>()).first)
        #expect(entry.kcal == 344)
        #expect(entry.score == nil)
        #expect(try context.fetchCount(FetchDescriptor<NutritionGoal>()) == 1)

        product.novaGroup = 1
        entry.inputMethod = InputMethod.voice.rawValue
        try context.save()
    }

    private func temporaryStoreURL() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appending(path: "store.sqlite")
    }
}
