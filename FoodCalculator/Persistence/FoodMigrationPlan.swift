import SwiftData

/// История схемы БД. Новая версия = новый `SchemaVN` в `schemas`
/// и стадия `VN-1 → VN` в `stages`.
enum FoodMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self, SchemaV3.self]
    }

    static var stages: [MigrationStage] {
        [migrateV1toV2, migrateV2toV3]
    }

    /// V1 → V2: добавлена таблица целей. Данные не преобразуются — лёгкая миграция.
    static let migrateV1toV2 = MigrationStage.lightweight(
        fromVersion: SchemaV1.self,
        toVersion: SchemaV2.self
    )

    /// V2 → V3: новые необязательные поля про степень обработки и способ записи — лёгкая миграция.
    static let migrateV2toV3 = MigrationStage.lightweight(
        fromVersion: SchemaV2.self,
        toVersion: SchemaV3.self
    )
}
