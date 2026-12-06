import SwiftData

/// История схемы БД. Новая версия = новый `SchemaVN` в `schemas`
/// и стадия `VN-1 → VN` в `stages`.
enum FoodMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}
