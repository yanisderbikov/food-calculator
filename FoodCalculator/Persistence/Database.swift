import Foundation
import SwiftData

enum Database {
    /// Создаёт контейнер SwiftData. Стор всегда открывается через `FoodMigrationPlan`,
    /// поэтому старые данные мигрируют на актуальную схему.
    static func makeContainer(url: URL? = nil, inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: CurrentSchema.self)
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else if let url {
            configuration = ModelConfiguration(schema: schema, url: url)
        } else {
            configuration = ModelConfiguration(schema: schema)
        }
        return try ModelContainer(
            for: schema,
            migrationPlan: FoodMigrationPlan.self,
            configurations: configuration
        )
    }
}
