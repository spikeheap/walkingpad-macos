public import Foundation

public struct DailyGoal: Sendable, Equatable, Codable {
    public let steps: Int
    public init(steps: Int) { self.steps = steps }
    public static let `default` = DailyGoal(steps: 8000)
}

public enum Goals {
    public static func isMet(steps: Int, goal: DailyGoal) -> Bool {
        steps >= goal.steps
    }

    /// Consecutive met-goal days ending on `today` (inclusive). 0 if today is unmet.
    /// - Precondition: `dailyTotals` must be day-bucketed (one entry per day, as
    ///   produced by `Aggregation.rollup(_:by: .day, ...)`). Passing week/month
    ///   buckets yields meaningless streaks.
    public static func currentStreak(dailyTotals: [PeriodTotals], goal: DailyGoal,
                                     today: Date, calendar: Calendar) -> Int {
        let metDays = Set(dailyTotals.filter { isMet(steps: $0.steps, goal: goal) }
                                     .map { calendar.startOfDay(for: $0.bucketStart) })
        var streak = 0
        var cursor = calendar.startOfDay(for: today)
        while metDays.contains(cursor) {
            streak += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor)!
        }
        return streak
    }

    /// Thresholds strictly crossed when total went from `previousTotalKm` to `newTotalKm`.
    public static func milestonesCrossed(previousTotalKm: Double, newTotalKm: Double,
                                         thresholdsKm: [Double]) -> [Double] {
        thresholdsKm.filter { $0 > previousTotalKm && $0 <= newTotalKm }
    }
}
