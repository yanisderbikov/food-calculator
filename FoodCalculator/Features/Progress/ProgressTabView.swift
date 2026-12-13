import Charts
import SwiftData
import SwiftUI

/// Вкладка «Прогресс»: график за неделю, цель и лог по дням.
struct ProgressTabView: View {
    @Query(sort: \MealEntry.eatenAt, order: .reverse) private var entries: [MealEntry]
    @Query(sort: \NutritionGoal.effectiveFrom) private var goals: [NutritionGoal]

    @State private var metric: Macro = .kcal
    @State private var isEditingGoal = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Показатель", selection: $metric) {
                        ForEach(Macro.allCases) { Text($0.shortTitle).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowSeparator(.hidden)

                    WeekChart(days: week, metric: metric, goals: goals)
                        .padding(.vertical, 4)
                } header: {
                    Text("Последние 7 дней")
                }

                QualitySection(analytics: QualityAnalytics.make(entries.map(\.analyticsEntry)))

                goalSection

                Section("По дням") {
                    if days.isEmpty {
                        Text("Здесь появятся дни, когда ты что-то записал в дневник.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(days) { summary in
                            NavigationLink {
                                DayLogList(day: summary.day)
                                    .navigationTitle(summary.day.dayTitle)
                                    .navigationBarTitleDisplayMode(.inline)
                            } label: {
                                DayRow(summary: summary, goal: goals.goal(on: summary.day))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Прогресс")
            .sheet(isPresented: $isEditingGoal) {
                GoalFormView(current: currentGoal)
            }
        }
    }

    @ViewBuilder
    private var goalSection: some View {
        Section {
            if let currentGoal {
                ForEach(Macro.allCases) { macro in
                    LabeledContent(macro.title) {
                        if let value = currentGoal.value(for: macro) {
                            Text("\(macro.formatted(value)) \(macro.unit)").monospacedDigit()
                        } else {
                            Text("—")
                        }
                    }
                }
                Button("Изменить цель", systemImage: "pencil") { isEditingGoal = true }
            } else {
                Button("Задать цель на день", systemImage: "target") { isEditingGoal = true }
            }
        } header: {
            Text("Цель на день")
        }
    }

    private var currentGoal: DailyGoal? {
        goals.goal(on: .now)
    }

    private var days: [DaySummary] {
        DaySummary.group(entries.map { ($0.eatenAt, $0.nutrition) })
    }

    private var week: [DaySummary] {
        DaySummary.lastDays(7, from: days)
    }
}

/// Столбики по дням; цвет — процент выполнения цели, пунктир — цель.
private struct WeekChart: View {
    let days: [DaySummary]
    let metric: Macro
    let goals: [NutritionGoal]

    var body: some View {
        Chart {
            ForEach(days) { summary in
                let value = metric.value(in: summary.nutrition)
                BarMark(
                    x: .value("День", summary.day, unit: .day),
                    y: .value(metric.title, value)
                )
                .foregroundStyle(color(for: summary))
                .cornerRadius(4)
            }

            if let target = goals.goal(on: .now)?.value(for: metric) {
                RuleMark(y: .value("Цель", target))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary)
                    .annotation(position: .top, alignment: .leading) {
                        Text("цель \(metric.formatted(target))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) {
                AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
            }
        }
        .frame(height: 180)
        .accessibilityLabel("График: \(metric.title) за 7 дней")
    }

    private func color(for summary: DaySummary) -> Color {
        guard let fraction = goals.goal(on: summary.day)?.fraction(for: metric, eaten: summary.nutrition) else {
            return .accentColor
        }
        return .goalProgress(fraction)
    }
}

/// Строка лога: день, калории и процент выполнения по каждому пункту.
private struct DayRow: View {
    let summary: DaySummary
    let goal: DailyGoal?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(summary.day.dayTitle)
                    .font(.headline)
                Spacer()
                Text("\(summary.nutrition.kcal.formattedKcal) ккал")
                    .monospacedDigit()
                    .foregroundStyle(kcalColor)
            }
            HStack(spacing: 12) {
                ForEach([Macro.protein, .fat, .carbs]) { macro in
                    macroLabel(macro)
                }
                Spacer()
                Text(mealsCount)
                    .foregroundStyle(.secondary)
            }
            .font(.footnote)
            .monospacedDigit()
        }
    }

    @ViewBuilder
    private func macroLabel(_ macro: Macro) -> some View {
        if let fraction = goal?.fraction(for: macro, eaten: summary.nutrition) {
            Text("\(macro.shortTitle) \(fraction.formattedPercent)")
                .fontWeight(.medium)
                .foregroundStyle(Color.goalProgress(fraction))
        } else {
            Text("\(macro.shortTitle) \(macro.value(in: summary.nutrition).formattedAmount)")
                .foregroundStyle(.secondary)
        }
    }

    private var kcalColor: Color {
        guard let fraction = goal?.fraction(for: .kcal, eaten: summary.nutrition) else { return .primary }
        return .goalProgress(fraction)
    }

    private var mealsCount: String {
        let count = summary.entriesCount
        let mod10 = count % 10, mod100 = count % 100
        let word = if mod10 == 1 && mod100 != 11 { "приём" }
            else if (2...4).contains(mod10) && !(12...14).contains(mod100) { "приёма" }
            else { "приёмов" }
        return "\(count) \(word)"
    }
}

#if DEBUG
#Preview {
    ProgressTabView()
        .modelContainer(SampleData.previewContainer)
}
#endif
