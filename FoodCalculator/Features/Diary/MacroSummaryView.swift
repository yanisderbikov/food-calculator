import SwiftUI

/// Шапка дня: калории крупно и три графы — белки, жиры, углеводы.
/// Если задана цель — каждая графа заполняется по проценту выполнения
/// и окрашивается от красного через жёлтый к зелёному.
struct MacroSummaryView: View {
    let nutrition: Nutrition
    var goal: DailyGoal?

    var body: some View {
        VStack(spacing: 16) {
            kcalBlock

            HStack(spacing: 0) {
                column(.protein)
                Divider()
                column(.fat)
                Divider()
                column(.carbs)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private var kcalBlock: some View {
        VStack(spacing: 6) {
            Text(nutrition.kcal.formattedKcal)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
                .contentTransition(.numericText())

            if let target = goal?.value(for: .kcal) {
                let fraction = nutrition.kcal / target
                Text("из \(target.formattedKcal) ккал · \(fraction.formattedPercent)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                ProgressView(value: min(fraction, 1))
                    .tint(.goalProgress(fraction))
                    .padding(.horizontal, 24)
            } else {
                Text("ккал")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func column(_ macro: Macro) -> some View {
        let value = macro.value(in: nutrition)
        VStack(spacing: 6) {
            if let target = goal?.value(for: macro) {
                let fraction = value / target
                Gauge(value: min(fraction, 1)) {
                    Text(macro.title)
                } currentValueLabel: {
                    Text(fraction.formattedPercent)
                        .monospacedDigit()
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .tint(.goalProgress(fraction))

                Text("\(value.formattedAmount) / \(target.formattedAmount) г")
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
            } else {
                Text("\(value.formattedAmount) г")
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            Text(macro.title)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    List {
        MacroSummaryView(
            nutrition: Nutrition(protein: 92.4, fat: 18, carbs: 160.5, kcal: 1240),
            goal: DailyGoal(kcal: 2000, protein: 120, fat: 60, carbs: 220)
        )
        MacroSummaryView(nutrition: Nutrition(protein: 92.4, fat: 18, carbs: 160.5, kcal: 1240))
    }
}
