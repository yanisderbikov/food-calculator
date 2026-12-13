import Foundation
import Observation
import SwiftData
import UIKit

/// Логика главного экрана: фраза или фото → черновик приёма пищи → запись в дневник.
@MainActor
@Observable
final class AssistantModel {
    struct Draft: Identifiable, Equatable {
        var id = UUID()
        var items: [FoodCandidate]
        var method: InputMethod
        var isSaved = false
        /// Записи дневника по id позиции — чтобы править и удалять уже записанное прямо из чата.
        var entryIDs: [UUID: PersistentIdentifier] = [:]
    }

    enum Turn: Identifiable, Equatable {
        case userSaid(id: UUID, text: String)
        case reply(id: UUID, text: String)
        case draft(Draft)
        case error(id: UUID, text: String)

        var id: UUID {
            switch self {
            case let .userSaid(id, _), let .reply(id, _), let .error(id, _): id
            case let .draft(draft): draft.id
            }
        }
    }

    private(set) var turns: [Turn] = []
    private(set) var isThinking = false
    let recorder = VoiceRecorder()
    private let openFoodFacts = OpenFoodFactsClient()

    // MARK: - Голос

    func toggleListening(context: ModelContext) async {
        switch recorder.state {
        case .idle:
            do {
                try await recorder.start()
            } catch {
                append(.error(id: UUID(), text: error.localizedDescription))
            }
        case .listening:
            let text = await recorder.stop()
            await handle(phrase: text, context: context)
        case .preparing, .finishing:
            break
        }
    }

    func handle(phrase: String, context: ModelContext) async {
        let phrase = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !phrase.isEmpty else { return }
        append(.userSaid(id: UUID(), text: phrase))
        // «Да», «записывай» — подтверждение последнего черновика голосом.
        let confirmations: Set<String> = ["да", "давай", "ок", "окей", "записывай", "запиши", "сохрани", "записать", "верно", "да записывай"]
        if confirmations.contains(VoiceMealParser.normalize(phrase)), let draft = lastUnsavedDraft {
            save(draftID: draft.id, context: context)
            return
        }

        isThinking = true
        defer { isThinking = false }

        // Apple Intelligence понимает свободную речь лучше; без неё — правила.
        var intent = await OnDeviceAI.parse(phrase) ?? .unknown
        if intent == .unknown { intent = VoiceMealParser.parse(phrase) }

        switch intent {
        case let .logFood(items):
            let resolver = FoodResolver(
                products: (try? context.fetch(FetchDescriptor<Product>())) ?? [],
                recipes: (try? context.fetch(FetchDescriptor<Recipe>())) ?? []
            )
            var candidates: [FoodCandidate] = []
            for item in items {
                candidates.append(await resolver.resolve(item))
            }
            append(.draft(Draft(items: candidates, method: .voice)))
        case .askSummary:
            let answer = await summary(context: context)
            append(.reply(id: UUID(), text: answer))
        case .undoLast:
            undoLast(context: context)
        case .unknown:
            let text = "Не понял. Скажи, например: «съел 200 грамм гречки с курицей» или «сколько я сегодня съел»."
            append(.reply(id: UUID(), text: text))
        }
    }

    // MARK: - Фото и штрихкод

    func handle(photo: UIImage) async {
        isThinking = true
        defer { isThinking = false }
        do {
            let candidate = try await FoodPhotoRecognizer.recognize(photo, openFoodFacts: openFoodFacts)
            append(.draft(Draft(items: [candidate], method: candidate.source == .openFoodFacts ? .barcode : .photo)))
        } catch {
            append(.error(id: UUID(), text: error.localizedDescription))
        }
    }

    func handle(barcode: String, context: ModelContext) async {
        isThinking = true
        defer { isThinking = false }
        // Сначала свой справочник: продукт могли уже сохранять.
        let digits = barcode
        let saved = try? context.fetch(FetchDescriptor<Product>(predicate: #Predicate { $0.barcode == digits })).first
        if let saved {
            let candidate = FoodCandidate(
                name: saved.name, barcode: barcode, per100g: saved.nutritionPer100g, grams: 100,
                nova: saved.nova, nutriScore: saved.nutriScore, ingredientsText: saved.ingredientsText,
                additives: saved.ingredientsText.map(NovaClassifier.additiveCodes) ?? [], source: .myProduct
            )
            append(.draft(Draft(items: [candidate], method: .barcode)))
            return
        }
        do {
            let candidate = try await openFoodFacts.product(barcode: barcode)
            append(.draft(Draft(items: [candidate], method: .barcode)))
        } catch {
            append(.error(id: UUID(), text: error.localizedDescription))
        }
    }

    // MARK: - Черновик

    /// Правка позиций. Если черновик уже записан — те же изменения сразу уходят в дневник.
    func update(draftID: UUID, items: [FoodCandidate], context: ModelContext) {
        guard let index = draftIndex(draftID), case var .draft(draft) = turns[index] else { return }
        if draft.isSaved {
            let kept = Set(items.map(\.id))
            for item in draft.items where !kept.contains(item.id) {
                if let entry = entry(for: item.id, in: draft, context: context) { context.delete(entry) }
                draft.entryIDs[item.id] = nil
            }
            for item in items {
                entry(for: item.id, in: draft, context: context)?.apply(item)
            }
        }
        draft.items = items
        if draft.items.isEmpty {
            turns.remove(at: index)
        } else {
            turns[index] = .draft(draft)
        }
    }

    func save(draftID: UUID, context: ModelContext) {
        guard let index = draftIndex(draftID), case var .draft(draft) = turns[index], !draft.isSaved else { return }
        let now = Date.now
        var created: [(UUID, MealEntry)] = []
        for item in draft.items where item.grams > 0 {
            let entry: MealEntry
            if item.source == .myRecipe, let name = item.recipeName,
               let recipe = try? context.fetch(FetchDescriptor<Recipe>(predicate: #Predicate { $0.name == name })).first {
                entry = MealEntry(recipe: recipe, grams: item.grams, eatenAt: now)
                entry.inputMethod = draft.method.rawValue
            } else {
                entry = MealEntry(candidate: item, method: draft.method, eatenAt: now)
            }
            context.insert(entry)
            created.append((item.id, entry))
        }
        // Сохраняем сразу, чтобы у записей были постоянные id для правки из чата.
        try? context.save()
        for (itemID, entry) in created {
            draft.entryIDs[itemID] = entry.persistentModelID
        }
        draft.isSaved = true
        turns[index] = .draft(draft)
    }

    /// Убрать карточку; если она уже записана — удалить и записи из дневника.
    func discard(draftID: UUID, context: ModelContext) {
        if let index = draftIndex(draftID), case let .draft(draft) = turns[index], draft.isSaved {
            for item in draft.items {
                if let entry = entry(for: item.id, in: draft, context: context) { context.delete(entry) }
            }
        }
        turns.removeAll { $0.id == draftID }
    }

    private func entry(for itemID: UUID, in draft: Draft, context: ModelContext) -> MealEntry? {
        guard let id = draft.entryIDs[itemID] else { return nil }
        // Запись могли уже удалить в «Дневнике» — тогда её просто нет.
        return try? context.fetch(FetchDescriptor<MealEntry>(predicate: #Predicate { $0.persistentModelID == id })).first
    }

    func saveToMyProducts(_ candidate: FoodCandidate, context: ModelContext) {
        context.insert(Product(candidate: candidate))
    }

    // MARK: - Ответы

    private func undoLast(context: ModelContext) {
        var descriptor = FetchDescriptor<MealEntry>(sortBy: [SortDescriptor(\.eatenAt, order: .reverse)])
        descriptor.fetchLimit = 1
        guard let last = try? context.fetch(descriptor).first else {
            append(.reply(id: UUID(), text: "Удалять нечего — дневник пуст."))
            return
        }
        let text = "Удалил «\(last.recipeName)», \(last.kcal.formattedKcal) ккал."
        context.delete(last)
        append(.reply(id: UUID(), text: text))
    }

    private func summary(context: ModelContext) async -> String {
        let entries = (try? context.fetch(FetchDescriptor<MealEntry>())) ?? []
        let goals = (try? context.fetch(FetchDescriptor<NutritionGoal>(sortBy: [SortDescriptor(\.effectiveFrom)]))) ?? []
        let today = entries.filter { Calendar.current.isDateInToday($0.eatenAt) }.map(\.nutrition).sum
        let analytics = QualityAnalytics.make(entries.map(\.analyticsEntry))
        let facts = analytics.summaryFacts(today: today, goalKcal: goals.goal(on: .now)?.kcal)
        return await OnDeviceAI.summarize(facts: facts) ?? facts
    }

    private func append(_ turn: Turn) {
        turns.append(turn)
    }

    private var lastUnsavedDraft: Draft? {
        for turn in turns.reversed() {
            if case let .draft(draft) = turn { return draft.isSaved ? nil : draft }
        }
        return nil
    }

    private func draftIndex(_ id: UUID) -> Int? {
        turns.firstIndex { $0.id == id }
    }
}

extension MealEntry {
    /// Обновить снимок записи по исправленной позиции.
    func apply(_ item: FoodCandidate) {
        let nutrition = item.nutrition
        grams = item.grams
        protein = nutrition.protein
        fat = nutrition.fat
        carbs = nutrition.carbs
        kcal = nutrition.kcal
        // У записи по рецепту оценка и NOVA считаются по рецепту — их не трогаем.
        guard recipe == nil else { return }
        recipeName = item.displayName
        novaGroup = item.nova?.rawValue
        score = item.score.value
    }

    var analyticsEntry: QualityAnalytics.Entry {
        QualityAnalytics.Entry(eatenAt: eatenAt, name: recipeName, kcal: kcal, nova: novaGroup, score: score)
    }
}
