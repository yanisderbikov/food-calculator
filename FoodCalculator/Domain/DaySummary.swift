import Foundation

/// Итог за один день: сумма БЖУ всех записей.
struct DaySummary: Identifiable, Equatable {
    let day: Date
    var nutrition: Nutrition
    var entriesCount: Int

    var id: Date { day }

    /// Группирует записи по дням, свежие дни первыми.
    static func group(_ entries: [(eatenAt: Date, nutrition: Nutrition)], calendar: Calendar = .current) -> [DaySummary] {
        var byDay: [Date: DaySummary] = [:]
        for entry in entries {
            let day = calendar.startOfDay(for: entry.eatenAt)
            var summary = byDay[day] ?? DaySummary(day: day, nutrition: .zero, entriesCount: 0)
            summary.nutrition = summary.nutrition + entry.nutrition
            summary.entriesCount += 1
            byDay[day] = summary
        }
        return byDay.values.sorted { $0.day > $1.day }
    }

    /// Последние `count` дней по порядку (старые → новые), пустые дни — с нулями.
    static func lastDays(_ count: Int, from summaries: [DaySummary], today: Date = .now, calendar: Calendar = .current) -> [DaySummary] {
        let todayStart = calendar.startOfDay(for: today)
        let byDay = Dictionary(uniqueKeysWithValues: summaries.map { ($0.day, $0) })
        return (0..<count).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { return nil }
            return byDay[day] ?? DaySummary(day: day, nutrition: .zero, entriesCount: 0)
        }
    }
}

extension Date {
    /// «Сегодня», «Вчера» или «понедельник, 1 декабря».
    var dayTitle: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(self) { return "Сегодня" }
        if calendar.isDateInYesterday(self) { return "Вчера" }
        return formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}
