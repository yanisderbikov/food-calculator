import SwiftData
import SwiftUI

@main
struct FoodCalculatorApp: App {
    let container: ModelContainer

    init() {
        #if DEBUG
        // UI-тесты запускают приложение на чистой БД в памяти.
        let inMemory = ProcessInfo.processInfo.arguments.contains("-inMemoryStore")
        #else
        let inMemory = false
        #endif
        do {
            container = try Database.makeContainer(inMemory: inMemory)
        } catch {
            fatalError("Не удалось открыть базу данных: \(error)")
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-seedSampleData") {
            SampleData.seedIfEmpty(container.mainContext)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
