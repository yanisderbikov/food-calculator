import SwiftData
import SwiftUI

/// Цель на день: ккал и БЖУ. Новая цель действует с сегодняшнего дня,
/// прошлые дни остаются со своей целью.
struct GoalFormView: View {
    let current: DailyGoal?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \NutritionGoal.effectiveFrom) private var goals: [NutritionGoal]

    @State private var kcal: Double?
    @State private var protein: Double?
    @State private var fat: Double?
    @State private var carbs: Double?

    init(current: DailyGoal?) {
        self.current = current
        _kcal = State(initialValue: current?.kcal)
        _protein = State(initialValue: current?.protein)
        _fat = State(initialValue: current?.fat)
        _carbs = State(initialValue: current?.carbs)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NumberFieldRow(title: "Калории", value: $kcal, unit: "ккал", placeholder: kcalPlaceholder)
                    NumberFieldRow(title: "Белки", value: $protein, unit: "г")
                    NumberFieldRow(title: "Жиры", value: $fat, unit: "г")
                    NumberFieldRow(title: "Углеводы", value: $carbs, unit: "г")
                } header: {
                    Text("В день")
                } footer: {
                    Text("Оставь поле пустым, если цель по нему не нужна. Если указаны Б, Ж и У, а калории нет — посчитаем их сами.")
                }

                if current != nil {
                    Section {
                        Button("Убрать цель", role: .destructive) {
                            save(DailyGoal())
                        }
                    }
                }
            }
            .navigationTitle("Цель")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save(draft) }
                        .disabled(!draft.isSet)
                }
            }
        }
    }

    private var estimatedKcal: Double? {
        guard let protein, let fat, let carbs else { return nil }
        return Nutrition.estimatedKcal(protein: protein, fat: fat, carbs: carbs)
    }

    private var kcalPlaceholder: String {
        estimatedKcal?.formattedKcal ?? "—"
    }

    private var draft: DailyGoal {
        DailyGoal(kcal: kcal ?? estimatedKcal, protein: protein, fat: fat, carbs: carbs)
    }

    /// Цель на сегодня: правим сегодняшнюю запись или добавляем новую.
    private func save(_ goal: DailyGoal) {
        let today = Calendar.current.startOfDay(for: .now)
        let target: NutritionGoal
        if let last = goals.last, Calendar.current.isDate(last.effectiveFrom, inSameDayAs: today) {
            target = last
        } else {
            target = NutritionGoal(effectiveFrom: today, kcal: nil, protein: nil, fat: nil, carbs: nil)
            context.insert(target)
        }
        target.kcal = goal.kcal
        target.protein = goal.protein
        target.fat = goal.fat
        target.carbs = goal.carbs
        dismiss()
    }
}

#if DEBUG
#Preview {
    GoalFormView(current: DailyGoal(kcal: 2000, protein: 120, fat: 60, carbs: 220))
        .modelContainer(SampleData.previewContainer)
}
#endif
