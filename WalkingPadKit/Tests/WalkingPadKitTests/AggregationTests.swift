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
        XCTAssertEqual(cal.dateComponents([.hour, .minute], from: bucket), DateComponents(hour: 0, minute: 0))
    }

    func testWeekBucketIsSameForSameIsoWeek() {
        let mon = date("2026-06-08T09:00:00Z")  // Monday
        let sun = date("2026-06-14T22:00:00Z")  // Sunday same ISO week
        XCTAssertEqual(Period.week.bucket(for: mon, calendar: cal),
                       Period.week.bucket(for: sun, calendar: cal))
    }

    func testMonthBucketIsFirstOfMonth() {
        let d = date("2026-06-09T14:30:00Z")
        let bucket = Period.month.bucket(for: d, calendar: cal)
        XCTAssertEqual(cal.component(.day, from: bucket), 1)
        XCTAssertEqual(cal.component(.month, from: bucket), 6)
    }
}
