import SwiftUI

extension Color {
    /// Цвет прогресса цели: красный → жёлтый → зелёный.
    static func goalProgress(_ fraction: Double) -> Color {
        Color(hue: GoalProgress.hue(for: fraction), saturation: 0.85, brightness: 0.85)
    }
}

extension Double {
    /// «42 %»
    var formattedPercent: String {
        formatted(.percent.precision(.fractionLength(0)))
    }
}
