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
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appending(path: "store.sqlite")

        do {
            let context = ModelContext(try Database.makeContainer(url: url))
            context.insert(Product(name: "Рис", proteinPer100g: 7, fatPer100g: 1, carbsPer100g: 79, kcalPer100g: 344))
            try context.save()
        }

        let reopened = ModelContext(try Database.makeContainer(url: url))
        let products = try reopened.fetch(FetchDescriptor<Product>())
        #expect(products.map(\.name) == ["Рис"])
    }
}
