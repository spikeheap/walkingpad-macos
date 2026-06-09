import XCTest

@testable import WalkingPadKit

final class AggregationTests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = TimeZone(identifier: "Europe/London")!
        return c
    }
    private func date(_ s: String) -> Date {
        let f = ISO8601DateFormatter()
        return f.date(from: s)!
    }

    func testDayBucketIsStartOfDay() {
        let d = date("2026-06-09T14:30:00Z")
        let bucket = Period.day.bucket(for: d, calendar: cal)
        XCTAssertEqual(
            cal.dateComponents([.hour, .minute], from: bucket), DateComponents(hour: 0, minute: 0))
    }

    func testWeekBucketIsSameForSameIsoWeek() {
        let mon = date("2026-06-08T09:00:00Z")  // Monday
        let sun = date("2026-06-14T22:00:00Z")  // Sunday same ISO week
        XCTAssertEqual(
            Period.week.bucket(for: mon, calendar: cal),
            Period.week.bucket(for: sun, calendar: cal))
    }

    func testMonthBucketIsFirstOfMonth() {
        let d = date("2026-06-09T14:30:00Z")
        let bucket = Period.month.bucket(for: d, calendar: cal)
        XCTAssertEqual(cal.component(.day, from: bucket), 1)
        XCTAssertEqual(cal.component(.month, from: bucket), 6)
    }

    private func session(_ startISO: String, steps: Int, km: Double, sec: Int) -> SessionTotals {
        SessionTotals(start: date(startISO), steps: steps, distanceKm: km, durationSec: sec)
    }

    func testRollupSumsByDay() {
        let sessions = [
            session("2026-06-09T08:00:00Z", steps: 1000, km: 0.8, sec: 600),
            session("2026-06-09T18:00:00Z", steps: 500, km: 0.4, sec: 300),
            session("2026-06-10T08:00:00Z", steps: 2000, km: 1.6, sec: 1200),
        ]
        let buckets = Aggregation.rollup(sessions, by: .day, calendar: cal)
        XCTAssertEqual(buckets.count, 2)
        XCTAssertEqual(buckets[0].steps, 1500)  // 9 June
        XCTAssertEqual(buckets[1].steps, 2000)  // 10 June
    }

    func testRollupSortedAscendingByBucket() {
        let sessions = [
            session("2026-06-10T08:00:00Z", steps: 2000, km: 1.6, sec: 1200),
            session("2026-06-09T08:00:00Z", steps: 1000, km: 0.8, sec: 600),
        ]
        let buckets = Aggregation.rollup(sessions, by: .day, calendar: cal)
        XCTAssertTrue(buckets[0].bucketStart < buckets[1].bucketStart)
    }

    func testRollupEmptyInput() {
        XCTAssertTrue(Aggregation.rollup([], by: .week, calendar: cal).isEmpty)
    }
}
