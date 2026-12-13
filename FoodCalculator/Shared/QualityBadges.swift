import SwiftUI

extension NovaGroup {
    var color: Color {
        switch self {
        case .unprocessed: .green
        case .culinaryIngredient: .mint
        case .processed: .orange
        case .ultraProcessed: .red
        }
    }
}

extension FoodScore.Grade {
    var color: Color {
        switch self {
        case .excellent: .green
        case .good: .mint
        case .mediocre: .orange
        case .poor: .red
        }
    }
}

/// Плашка «NOVA 4» цветом степени обработки.
struct NovaBadge: View {
    let nova: NovaGroup?

    var body: some View {
        Text(nova?.shortTitle ?? "NOVA ?")
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(nova?.color ?? .secondary)
            .background((nova?.color ?? .secondary).opacity(0.15), in: Capsule())
            .accessibilityLabel(nova?.title ?? "Степень обработки неизвестна")
    }
}

/// Кружок с оценкой 0…100.
struct ScoreBadge: View {
    let score: Int
    var size: CGFloat = 34

    private var grade: FoodScore.Grade {
        FoodScore(value: score, reasons: []).grade
    }

    var body: some View {
        ZStack {
            Circle().stroke(grade.color.opacity(0.2), lineWidth: 3)
            Circle()
                .trim(from: 0, to: CGFloat(score) / 100)
                .stroke(grade.color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(score)")
                .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Оценка \(score) из 100, \(grade.title)")
    }
}
