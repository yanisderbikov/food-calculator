import Foundation

/// Аналитика качества питания за период: насколько обработана еда и средняя оценка.
/// Чистая логика — на вход простые записи, без SwiftData.
struct QualityAnalytics: Equatable {
    struct Entry {
        var eatenAt: Date
        var name: String
        var kcal: Double
        var nova: Int?
        var score: Int?
    }

    struct DayPoint: Identifiable, Equatable {
        var day: Date
        /// Средняя оценка за день (по калориям), `nil` — нет оценённых записей.
        var score: Int?
        /// Доля калорий из ультраобработанной еды (0…1) среди записей с известной NOVA.
        var ultraShare: Double?
        var id: Date { day }
    }

    struct Offender: Identifiable, Equatable {
        var name: String
        var kcal: Double
        var times: Int
        var id: String { name }
    }

    /// Доля калорий по группам NOVA (1…4); неизвестные — отдельно в `unknownShare`.
    var shareByNova: [NovaGroup: Double]
    var unknownShare: Double
    var averageScore: Int?
    var days: [DayPoint]
    /// Ультраобработанное, что чаще всего ешь, — по калориям.
    var topUltraProcessed: [Offender]

    var ultraShare: Double { shareByNova[.ultraProcessed] ?? 0 }
    /// Доля «настоящей еды»: NOVA 1 + 2.
    var wholeFoodShare: Double { (shareByNova[.unprocessed] ?? 0) + (shareByNova[.culinaryIngredient] ?? 0) }

    static func make(
        _ entries: [Entry],
        lastDays count: Int = 7,
        today: Date = .now,
        calendar: Calendar = .current
    ) -> QualityAnalytics {
        let todayStart = calendar.startOfDay(for: today)
        guard let from = calendar.date(byAdding: .day, value: -(count - 1), to: todayStart) else {
            return QualityAnalytics(shareByNova: [:], unknownShare: 0, averageScore: nil, days: [], topUltraProcessed: [])
        }
        let inRange = entries.filter { $0.eatenAt >= from && $0.kcal > 0 }

        let total = inRange.reduce(0) { $0 + $1.kcal }
        var share: [NovaGroup: Double] = [:]
        var unknown = 0.0
        for entry in inRange where total > 0 {
            if let nova = entry.nova.flatMap(NovaGroup.init(rawValue:)) {
                share[nova, default: 0] += entry.kcal / total
            } else {
                unknown += entry.kcal / total
            }
        }

        let days: [DayPoint] = (0..<count).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { return nil }
            let dayEntries = inRange.filter { calendar.isDate($0.eatenAt, inSameDayAs: day) }
            return DayPoint(day: day, score: weightedScore(dayEntries), ultraShare: ultraShare(dayEntries))
        }

        var offenders: [String: Offender] = [:]
        for entry in inRange where entry.nova == NovaGroup.ultraProcessed.rawValue {
            var item = offenders[entry.name] ?? Offender(name: entry.name, kcal: 0, times: 0)
            item.kcal += entry.kcal
            item.times += 1
            offenders[entry.name] = item
        }

        return QualityAnalytics(
            shareByNova: share,
            unknownShare: unknown,
            averageScore: weightedScore(inRange),
            days: days,
            topUltraProcessed: offenders.values.sorted { $0.kcal > $1.kcal }.prefix(5).map { $0 }
        )
    }

    static func weightedScore(_ entries: [Entry]) -> Int? {
        let scored = entries.filter { $0.score != nil && $0.kcal > 0 }
        let total = scored.reduce(0) { $0 + $1.kcal }
        guard total > 0 else { return nil }
        let sum = scored.reduce(0) { $0 + Double($1.score ?? 0) * $1.kcal }
        return Int((sum / total).rounded())
    }

    static func ultraShare(_ entries: [Entry]) -> Double? {
        let known = entries.filter { $0.nova != nil }
        let total = known.reduce(0) { $0 + $1.kcal }
        guard total > 0 else { return nil }
        let ultra = known.filter { $0.nova == NovaGroup.ultraProcessed.rawValue }.reduce(0) { $0 + $1.kcal }
        return ultra / total
    }

    /// Текстовые факты для голосового ответа.
    func summaryFacts(today: Nutrition, goalKcal: Double?) -> String {
        var parts = ["Сегодня: \(Int(today.kcal)) ккал, белки \(Int(today.protein)) г, жиры \(Int(today.fat)) г, углеводы \(Int(today.carbs)) г."]
        if let goalKcal {
            parts.append("Цель \(Int(goalKcal)) ккал, осталось \(Int(max(0, goalKcal - today.kcal))) ккал.")
        }
        if let averageScore {
            parts.append("Средняя оценка еды за неделю \(averageScore) из 100.")
        }
        if ultraShare > 0 {
            parts.append("Ультраобработанная еда — \(Int((ultraShare * 100).rounded())) % калорий за неделю.")
        }
        if let top = topUltraProcessed.first {
            parts.append("Больше всего ультраобработанных калорий даёт: \(top.name).")
        }
        return parts.joined(separator: " ")
    }
}
