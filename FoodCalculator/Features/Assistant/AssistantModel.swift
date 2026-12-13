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
            Speaker.shared.stop()
            do {
                try await recorder.start()
            } catch {
                append(.error(id: UUID(), text: error.localizedDescription))
            }
        case .listening:
            let text = await recorder.stop()
            await handle(phrase: text, context: context)
        case .finishing:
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
            Speaker.shared.say(spokenDraft(candidates))
        case .askSummary:
            let answer = await summary(context: context)
            append(.reply(id: UUID(), text: answer))
            Speaker.shared.say(answer)
        case .undoLast:
            undoLast(context: context)
        case .unknown:
            let text = "Не понял. Скажи, например: «съел 200 грамм гречки с курицей» или «сколько я сегодня съел»."
            append(.reply(id: UUID(), text: text))
            Speaker.shared.say("Не понял, повтори, пожалуйста.")
        }
    }

    // MARK: - Фото и штрихкод

    func handle(photo: UIImage) async {
        isThinking = true
        defer { isThinking = false }
        do {
            let candidate = try await FoodPhotoRecognizer.recognize(photo, openFoodFacts: openFoodFacts)
            append(.draft(Draft(items: [candidate], method: candidate.source == .openFoodFacts ? .barcode : .photo)))
            Speaker.shared.say(spokenDraft([candidate]))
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
            Speaker.shared.say(spokenDraft([candidate]))
        } catch {
            append(.error(id: UUID(), text: error.localizedDescription))
        }
    }

    // MARK: - Черновик

    func update(draftID: UUID, items: [FoodCandidate]) {
        guard let index = draftIndex(draftID), case var .draft(draft) = turns[index] else { return }
        draft.items = items
        turns[index] = .draft(draft)
    }

    func save(draftID: UUID, context: ModelContext) {
        guard let index = draftIndex(draftID), case var .draft(draft) = turns[index], !draft.isSaved else { return }
        let now = Date.now
        for item in draft.items where item.grams > 0 {
            if item.source == .myRecipe, let name = item.recipeName,
               let recipe = try? context.fetch(FetchDescriptor<Recipe>(predicate: #Predicate { $0.name == name })).first {
                let entry = MealEntry(recipe: recipe, grams: item.grams, eatenAt: now)
                entry.inputMethod = draft.method.rawValue
                context.insert(entry)
            } else {
                context.insert(MealEntry(candidate: item, method: draft.method, eatenAt: now))
            }
        }
        draft.isSaved = true
        turns[index] = .draft(draft)
        let kcal = draft.items.totalNutrition.kcal
        Speaker.shared.say("Записал, \(Int(kcal.rounded())) килокалорий.")
    }

    func discard(draftID: UUID) {
        turns.removeAll { $0.id == draftID }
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
        Speaker.shared.say(text)
    }

    private func summary(context: ModelContext) async -> String {
        let entries = (try? context.fetch(FetchDescriptor<MealEntry>())) ?? []
        let goals = (try? context.fetch(FetchDescriptor<NutritionGoal>(sortBy: [SortDescriptor(\.effectiveFrom)]))) ?? []
        let today = entries.filter { Calendar.current.isDateInToday($0.eatenAt) }.map(\.nutrition).sum
        let analytics = QualityAnalytics.make(entries.map(\.analyticsEntry))
        let facts = analytics.summaryFacts(today: today, goalKcal: goals.goal(on: .now)?.kcal)
        return await OnDeviceAI.summarize(facts: facts) ?? facts
    }

    private func spokenDraft(_ items: [FoodCandidate]) -> String {
        let names = items.map(\.name).joined(separator: ", ")
        let kcal = Int(items.totalNutrition.kcal.rounded())
        var text = "\(names): \(kcal) килокалорий."
        if items.contains(where: { $0.nova == .ultraProcessed }) {
            text += " Есть ультраобработанное."
        }
        return text + " Записать?"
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
    var analyticsEntry: QualityAnalytics.Entry {
        QualityAnalytics.Entry(eatenAt: eatenAt, name: recipeName, kcal: kcal, nova: novaGroup, score: score)
    }
}
