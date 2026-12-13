import Charts
import SwiftUI

/// «Качество питания» за 7 дней: доля калорий по степени обработки (NOVA),
/// средняя оценка по дням и что из ультраобработанного ешь чаще всего.
struct QualitySection: View {
    let analytics: QualityAnalytics

    var body: some View {
        Section {
            if analytics.shareByNova.isEmpty && analytics.unknownShare == 0 {
                Text("Записывай еду голосом или камерой — здесь появится, насколько она обработана.")
                    .foregroundStyle(.secondary)
            } else {
                summaryRow
                novaBar
                scoreChart
                if !analytics.topUltraProcessed.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Больше всего ультраобработанного")
                            .font(.subheadline.weight(.medium))
                        ForEach(analytics.topUltraProcessed) { item in
                            HStack {
                                Text(item.name).lineLimit(1)
                                Spacer()
                                Text("\(item.kcal.formattedKcal) ккал · \(item.times)×")
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            .font(.footnote)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        } header: {
            Text("Качество питания · 7 дней")
        } footer: {
            Text("NOVA — степень обработки: 1 натуральные продукты … 4 ультраобработанные. Оценка 0–100 учитывает обработку, Nutri-Score и добавки.")
        }
    }

    private var summaryRow: some View {
        HStack(spacing: 16) {
            if let score = analytics.averageScore {
                ScoreBadge(score: score, size: 52)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Натуральная еда: \(percent(analytics.wholeFoodShare))")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.green)
                Text("Ультраобработанная: \(percent(analytics.ultraShare))")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(analytics.ultraShare > 0.3 ? .red : .secondary)
            }
        }
        .padding(.vertical, 4)
    }

    /// Одна полоса долей калорий по группам NOVA.
    private var novaBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geometry in
                HStack(spacing: 2) {
                    ForEach(NovaGroup.allCases) { group in
                        let share = analytics.shareByNova[group] ?? 0
                        if share > 0 {
                            Rectangle()
                                .fill(group.color)
                                .frame(width: max(2, geometry.size.width * share))
                        }
                    }
                    if analytics.unknownShare > 0 {
                        Rectangle()
                            .fill(.quaternary)
                            .frame(width: max(2, geometry.size.width * analytics.unknownShare))
                    }
                }
                .clipShape(Capsule())
            }
            .frame(height: 12)

            HStack(spacing: 10) {
                ForEach(NovaGroup.allCases) { group in
                    HStack(spacing: 3) {
                        Circle().fill(group.color).frame(width: 7, height: 7)
                        Text("\(group.rawValue): \(percent(analytics.shareByNova[group] ?? 0))")
                    }
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(NovaGroup.allCases.map { "\($0.title) \(percent(analytics.shareByNova[$0] ?? 0))" }.joined(separator: ", "))
    }

    private var scoreChart: some View {
        Chart {
            ForEach(analytics.days) { point in
                if let score = point.score {
                    BarMark(
                        x: .value("День", point.day, unit: .day),
                        y: .value("Оценка", score)
                    )
                    .foregroundStyle(FoodScore(value: score, reasons: []).grade.color)
                    .cornerRadius(4)
                }
            }
        }
        .chartYScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) {
                AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
            }
        }
        .frame(height: 120)
        .accessibilityLabel("Оценка еды по дням")
    }

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded())) %"
    }
}
