import XCTest

@testable import WalkingPadKit

final class MaintenanceTests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = TimeZone(identifier: "Europe/London")!
        return c
    }
    private func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
    private func session(_ iso: String, sec: Int) -> SessionTotals {
        SessionTotals(start: date(iso), steps: 0, distanceKm: 0, durationSec: sec)
    }

    func testNotDueWhenUnderBothThresholds() {
        let serviced = date("2026-06-01T00:00:00Z")
        let now = date("2026-06-10T00:00:00Z")  // 9 days
        let sessions = [session("2026-06-05T00:00:00Z", sec: 3600)]  // 1 h
        let s = Maintenance.status(
            sessions: sessions, lastServiced: serviced, now: now, calendar: cal)
        XCTAssertFalse(s.isDue)
        XCTAssertEqual(s.usedHours, 1.0, accuracy: 0.001)
        XCTAssertEqual(s.daysSinceService, 9)
    }

    func testDueByHours() {
        let serviced = date("2026-06-01T00:00:00Z")
        let now = date("2026-06-05T00:00:00Z")
        let sessions = [session("2026-06-02T00:00:00Z", sec: 30 * 3600)]  // 30 h
        let s = Maintenance.status(
            sessions: sessions, lastServiced: serviced, now: now, calendar: cal)
        XCTAssertTrue(s.hoursDue)
        XCTAssertTrue(s.isDue)
    }

    func testDueByDays() {
        let serviced = date("2026-03-01T00:00:00Z")
        let now = date("2026-06-01T00:00:00Z")  // 92 days
        let s = Maintenance.status(
            sessions: [], lastServiced: serviced, now: now, calendar: cal)
        XCTAssertTrue(s.daysDue)
        XCTAssertTrue(s.isDue)
    }

    func testIgnoresSessionsBeforeService() {
        let serviced = date("2026-06-01T00:00:00Z")
        let now = date("2026-06-03T00:00:00Z")
        let sessions = [
            session("2026-05-20T00:00:00Z", sec: 40 * 3600),  // before service — ignored
            session("2026-06-02T00:00:00Z", sec: 3600),  // 1 h counts
        ]
        let s = Maintenance.status(
            sessions: sessions, lastServiced: serviced, now: now, calendar: cal)
        XCTAssertEqual(s.usedHours, 1.0, accuracy: 0.001)
        XCTAssertFalse(s.hoursDue)
    }

    func testCustomPolicy() {
        let serviced = date("2026-06-01T00:00:00Z")
        let now = date("2026-06-02T00:00:00Z")
        let sessions = [session("2026-06-01T12:00:00Z", sec: 6 * 3600)]  // 6 h
        let policy = MaintenancePolicy(maxHours: 5, maxDays: 30)
        let s = Maintenance.status(
            sessions: sessions, lastServiced: serviced, now: now, calendar: cal, policy: policy)
        XCTAssertTrue(s.hoursDue)
    }
}
