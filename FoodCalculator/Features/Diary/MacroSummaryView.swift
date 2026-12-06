import SwiftUI

/// Шапка дневника: калории крупно и три графы — белки, жиры, углеводы.
struct MacroSummaryView: View {
    let nutrition: Nutrition

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 2) {
                Text(nutrition.kcal.formattedKcal)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("ккал")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 0) {
                column(title: "Белки", value: nutrition.protein)
                Divider()
                column(title: "Жиры", value: nutrition.fat)
                Divider()
                column(title: "Углеводы", value: nutrition.carbs)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private func column(title: String, value: Double) -> some View {
        VStack(spacing: 2) {
            Text("\(value.formattedAmount) г")
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(title)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    List {
        MacroSummaryView(nutrition: Nutrition(protein: 92.4, fat: 18, carbs: 160.5, kcal: 1240))
    }
}
