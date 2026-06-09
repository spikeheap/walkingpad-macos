import XCTest

@testable import WalkingPadKit

final class GoalsTests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = TimeZone(identifier: "Europe/London")!
        return c
    }
    private func day(_ s: String, steps: Int) -> PeriodTotals {
        let d = ISO8601DateFormatter().date(from: s + "T12:00:00Z")!
        return PeriodTotals(
            bucketStart: cal.startOfDay(for: d), steps: steps, distanceKm: 0, durationSec: 0)
    }

    func testGoalMet() {
        XCTAssertTrue(Goals.isMet(steps: 8000, goal: DailyGoal(steps: 8000)))
        XCTAssertFalse(Goals.isMet(steps: 7999, goal: DailyGoal(steps: 8000)))
    }

    func testCurrentStreakCountsConsecutiveMetDaysEndingToday() {
        let today = day("2026-06-09", steps: 9000)
        let days = [day("2026-06-07", steps: 9000), day("2026-06-08", steps: 9000), today]
        XCTAssertEqual(
            Goals.currentStreak(
                dailyTotals: days, goal: DailyGoal(steps: 8000),
                today: today.bucketStart, calendar: cal), 3)
    }

    func testStreakBreaksOnMissedDay() {
        let days = [
            day("2026-06-07", steps: 9000), day("2026-06-08", steps: 100),
            day("2026-06-09", steps: 9000),
        ]
        XCTAssertEqual(
            Goals.currentStreak(
                dailyTotals: days, goal: DailyGoal(steps: 8000),
                today: days[2].bucketStart, calendar: cal), 1)
    }

    func testLifetimeStepMilestoneCrossed() {
        XCTAssertEqual(
            Goals.milestonesCrossed(
                previousTotalKm: 999.0, newTotalKm: 1001.0,
                thresholdsKm: [100, 500, 1000]), [1000])
    }

    func testStreakZeroWhenTodayUnmet() {
        let days = [
            day("2026-06-07", steps: 9000), day("2026-06-08", steps: 9000),
            day("2026-06-09", steps: 100),
        ]
        XCTAssertEqual(
            Goals.currentStreak(
                dailyTotals: days, goal: DailyGoal(steps: 8000),
                today: days[2].bucketStart, calendar: cal), 0)
    }

    func testMilestonesNoneCrossed() {
        XCTAssertEqual(
            Goals.milestonesCrossed(
                previousTotalKm: 100.0, newTotalKm: 120.0,
                thresholdsKm: [100, 500, 1000]), [])
    }

    func testMilestonesMultipleCrossedInInputOrder() {
        XCTAssertEqual(
            Goals.milestonesCrossed(
                previousTotalKm: 90.0, newTotalKm: 1001.0,
                thresholdsKm: [100, 500, 1000]), [100, 500, 1000])
    }
}
