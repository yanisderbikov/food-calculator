import Foundation
import Testing
@testable import FoodCalculator

struct GoalTests {
    @Test func hueGoesFromRedThroughYellowToGreen() {
        #expect(GoalProgress.hue(for: 0) == 0)
        #expect(abs(GoalProgress.hue(for: 0.5) - 1.0 / 6.0) < 0.0001)
        #expect(abs(GoalProgress.hue(for: 1) - 1.0 / 3.0) < 0.0001)
        #expect(GoalProgress.hue(for: 1.4) == GoalProgress.hue(for: 1))
        #expect(GoalProgress.hue(for: -1) == 0)
    }

    @Test func fractionPerMacro() {
        let goal = DailyGoal(kcal: 2000, protein: 100, fat: nil, carbs: 0)
        let eaten = Nutrition(protein: 50, fat: 10, carbs: 20, kcal: 1000)
        #expect(goal.fraction(for: .kcal, eaten: eaten) == 0.5)
        #expect(goal.fraction(for: .protein, eaten: eaten) == 0.5)
        #expect(goal.fraction(for: .fat, eaten: eaten) == nil)
        #expect(goal.fraction(for: .carbs, eaten: eaten) == nil)
    }

    @Test func goalForDayUsesGoalActiveThatDay() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let day = { (offset: Int) in calendar.date(byAdding: .day, value: offset, to: today)! }
        let goals = [
            NutritionGoal(effectiveFrom: day(-10), kcal: 1800, protein: nil, fat: nil, carbs: nil),
            NutritionGoal(effectiveFrom: day(-3), kcal: 2200, protein: nil, fat: nil, carbs: nil),
        ]
        #expect(goals.goal(on: day(-20))?.kcal == 1800) // до первой цели — первая цель
        #expect(goals.goal(on: day(-5))?.kcal == 1800)
        #expect(goals.goal(on: day(-3).addingTimeInterval(3600))?.kcal == 2200)
        #expect(goals.goal(on: today)?.kcal == 2200)
    }

    @Test func clearedGoalMeansNoGoal() {
        let goals = [NutritionGoal(effectiveFrom: .now, kcal: nil, protein: nil, fat: nil, carbs: nil)]
        #expect(goals.goal(on: .now) == nil)
        #expect([NutritionGoal]().goal(on: .now) == nil)
    }
}

struct MealAmountTests {
    @Test func portionsConvertToGrams() {
        #expect(MealAmount.portions(0.5).grams(recipeWeight: 400) == 200)
        #expect(MealAmount.portions(1).grams(recipeWeight: 400) == 400)
        #expect(MealAmount.grams(150).grams(recipeWeight: 400) == 150)
    }

    @Test func portionLabels() {
        #expect(MealAmount.portionPresets.map(MealAmount.portionLabel) == ["¼", "⅓", "½", "1", "1½", "2"])
    }
}

struct DaySummaryTests {
    @Test func groupsEntriesByDayNewestFirst() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let n = Nutrition(protein: 1, fat: 1, carbs: 1, kcal: 10)
        let summaries = DaySummary.group([
            (yesterday.addingTimeInterval(3600), n),
            (today.addingTimeInterval(3600), n),
            (today.addingTimeInterval(7200), n),
        ])
        #expect(summaries.map(\.day) == [today, yesterday])
        #expect(summaries.map(\.entriesCount) == [2, 1])
        #expect(summaries[0].nutrition.kcal == 20)
    }

    @Test func lastDaysFillsEmptyDays() {
        let today = Calendar.current.startOfDay(for: .now)
        let week = DaySummary.lastDays(7, from: [DaySummary(day: today, nutrition: .zero, entriesCount: 3)])
        #expect(week.count == 7)
        #expect(week.last?.day == today)
        #expect(week.last?.entriesCount == 3)
        #expect(week.first?.entriesCount == 0)
    }
}
