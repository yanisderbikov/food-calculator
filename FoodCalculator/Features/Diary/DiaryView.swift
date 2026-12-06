import SwiftData
import SwiftUI

/// Вкладка «Дневник»: итог БЖУ за день и что было съедено.
struct DiaryView: View {
    @State private var day = Date.now
    @State private var isAddingMeal = false

    var body: some View {
        NavigationStack {
            DayLogList(day: day)
                .navigationTitle(title)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        DatePicker("День", selection: $day, displayedComponents: .date)
                            .labelsHidden()
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Добавить", systemImage: "plus") { isAddingMeal = true }
                    }
                }
                .sheet(isPresented: $isAddingMeal) {
                    AddMealView(day: day)
                }
        }
    }

    private var title: String {
        Calendar.current.isDateInToday(day) ? "Сегодня" : day.formatted(.dateTime.day().month(.wide))
    }
}

/// Итог и записи за конкретный день (вынесен ради динамического `@Query`).
/// Используется в «Дневнике» и в логе дня на вкладке «Прогресс».
struct DayLogList: View {
    let day: Date

    @Environment(\.modelContext) private var context
    @Query private var entries: [MealEntry]
    @Query(sort: \NutritionGoal.effectiveFrom) private var goals: [NutritionGoal]
    @State private var isEditingGoal = false

    init(day: Date) {
        self.day = day
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        _entries = Query(
            filter: #Predicate<MealEntry> { $0.eatenAt >= start && $0.eatenAt < end },
            sort: \MealEntry.eatenAt
        )
    }

    var body: some View {
        List {
            Section {
                MacroSummaryView(nutrition: entries.map(\.nutrition).sum, goal: goal)
                if goal == nil {
                    Button("Задать цель на день", systemImage: "target") { isEditingGoal = true }
                }
            }

            Section("Приёмы пищи") {
                if entries.isEmpty {
                    Text("Пока ничего. Нажми «+», чтобы добавить, что съел.")
                        .accessibilityIdentifier("emptyDayHint")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(entries) { entry in
                        MealEntryRow(entry: entry)
                            .swipeActions {
                                DeleteSwipeButton { context.delete(entry) }
                            }
                    }
                }
            }
        }
        .animation(.default, value: entries.count)
        .sheet(isPresented: $isEditingGoal) {
            GoalFormView(current: nil)
        }
    }

    private var goal: DailyGoal? {
        goals.goal(on: day)
    }
}

private struct MealEntryRow: View {
    let entry: MealEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.recipeName)
                    .font(.headline)
                Spacer()
                Text("\(entry.kcal.formattedKcal) ккал")
                    .monospacedDigit()
            }
            HStack {
                Text("\(entry.grams.formattedAmount) г · \(entry.eatenAt.formatted(date: .omitted, time: .shortened))")
                Spacer()
                Text(entry.nutrition.macrosLine)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
    }
}

#if DEBUG
#Preview {
    DiaryView()
        .modelContainer(SampleData.previewContainer)
}
#endif
