import SwiftData

/// Актуальная версия схемы. Код приложения использует только эти алиасы,
/// поэтому переход на новую версию меняет одну строку здесь.
typealias CurrentSchema = SchemaV2

typealias Product = CurrentSchema.Product
typealias Recipe = CurrentSchema.Recipe
typealias RecipeIngredient = CurrentSchema.RecipeIngredient
typealias MealEntry = CurrentSchema.MealEntry
typealias NutritionGoal = CurrentSchema.NutritionGoal
