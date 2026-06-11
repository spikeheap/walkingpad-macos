import XCTest

@testable import WalkingPadKit

final class SessionRecorderTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)
    private func at(_ sec: Int) -> Date { t0.addingTimeInterval(TimeInterval(sec)) }
    private func status(speed: Double, steps: Int, km: Double, elapsed: Int) -> BeltStatus {
        BeltStatus(
            state: speed > 0 ? .running : .standby, mode: .manual,
            speedKmh: speed, elapsed: TimeInterval(elapsed), distanceKm: km, steps: steps)
    }

    func testEmitsSessionAfterIdleTimeout() {
        var recorder = SessionRecorder(idleTimeout: 30)
        var emitted: [RecordedSession] = []
        let events: [(BeltStatus, Date)] = [
            (status(speed: 0, steps: 0, km: 0, elapsed: 0), at(0)),
            (status(speed: 3, steps: 100, km: 0.1, elapsed: 60), at(60)),
            (status(speed: 3, steps: 600, km: 0.5, elapsed: 360), at(360)),
            (status(speed: 0, steps: 600, km: 0.5, elapsed: 360), at(370)),  // stopped
            (status(speed: 0, steps: 600, km: 0.5, elapsed: 360), at(401)),  // 31s idle -> emit
        ]
        for (s, t) in events { if let done = recorder.ingest(s, at: t) { emitted.append(done) } }

        XCTAssertEqual(emitted.count, 1)
        XCTAssertEqual(emitted[0].steps, 600)
        XCTAssertEqual(emitted[0].distanceKm, 0.5, accuracy: 0.001)
        XCTAssertEqual(emitted[0].start, at(60))  // first moving sample
        XCTAssertEqual(emitted[0].source, .live)
    }

    func testNoEmitWhileStillWithinTimeout() {
        var recorder = SessionRecorder(idleTimeout: 30)
        _ = recorder.ingest(status(speed: 3, steps: 100, km: 0.1, elapsed: 60), at: at(0))
        let r = recorder.ingest(status(speed: 0, steps: 100, km: 0.1, elapsed: 60), at: at(20))
        XCTAssertNil(r)  // only 20s idle
    }

    func testResumingBeforeTimeoutKeepsOneSession() {
        var recorder = SessionRecorder(idleTimeout: 30)
        _ = recorder.ingest(status(speed: 3, steps: 100, km: 0.1, elapsed: 60), at: at(0))
        _ = recorder.ingest(status(speed: 0, steps: 100, km: 0.1, elapsed: 60), at: at(10))
        // resumed before the idle timeout — should stay one session
        _ = recorder.ingest(status(speed: 3, steps: 300, km: 0.3, elapsed: 180), at: at(20))
        let done = recorder.ingest(status(speed: 0, steps: 300, km: 0.3, elapsed: 180), at: at(60))
        XCTAssertNil(done)  // not yet timed out after resume
        let done2 = recorder.ingest(status(speed: 0, steps: 300, km: 0.3, elapsed: 180), at: at(95))
        XCTAssertEqual(done2?.steps, 300)
    }

    func testMaxSpeedTracked() {
        var recorder = SessionRecorder(idleTimeout: 30)
        _ = recorder.ingest(status(speed: 2, steps: 50, km: 0.05, elapsed: 30), at: at(0))
        _ = recorder.ingest(status(speed: 5, steps: 200, km: 0.2, elapsed: 120), at: at(60))
        _ = recorder.ingest(status(speed: 0, steps: 200, km: 0.2, elapsed: 120), at: at(70))
        let done = recorder.ingest(status(speed: 0, steps: 200, km: 0.2, elapsed: 120), at: at(105))
        XCTAssertEqual(done?.maxSpeedKmh, 5)
    }

    func testZeroDistanceSessionHasZeroAvgSpeedNotNaN() {
        var recorder = SessionRecorder(idleTimeout: 30)
        _ = recorder.ingest(status(speed: 3, steps: 100, km: 0, elapsed: 60), at: at(0))
        _ = recorder.ingest(status(speed: 0, steps: 100, km: 0, elapsed: 60), at: at(10))
        let done = recorder.ingest(status(speed: 0, steps: 100, km: 0, elapsed: 60), at: at(45))
        XCTAssertEqual(done?.avgSpeedKmh, 0)
        XCTAssertFalse(done?.avgSpeedKmh.isNaN ?? true)
    }

    private func session(steps: Int, km: Double, source: SessionSource = .live) -> RecordedSession {
        RecordedSession(
            start: at(0), end: at(600), durationSec: 600, steps: steps,
            distanceKm: km, avgSpeedKmh: 3.6, maxSpeedKmh: 4, source: source)
    }

    func testBackfillSkippedWhenTotalsMatchExisting() {
        let lastRecord = status(speed: 0, steps: 800, km: 0.6, elapsed: 600)
        XCTAssertNil(
            SessionRecorder.backfillSession(
                from: lastRecord, existing: [session(steps: 800, km: 0.6)], now: at(700)))
    }

    func testBackfillSkippedWhenAnExistingNonLatestSessionMatches() {
        // Regression: the belt re-reports an older run, which is NOT the most recent
        // stored session. The old single-session check missed it and duplicated the run
        // on every reconnect. The match here is the second element, not the first.
        let lastRecord = status(speed: 0, steps: 800, km: 0.6, elapsed: 600)
        let existing = [session(steps: 120, km: 0.08), session(steps: 800, km: 0.6)]
        XCTAssertNil(
            SessionRecorder.backfillSession(from: lastRecord, existing: existing, now: at(700)))
    }

    func testBackfillSkippedWhenAlreadyBackfilled() {
        // Once a run is backfilled, the same belt record on the next connect must not
        // duplicate it — a prior `.backfill` row counts as already represented.
        let lastRecord = status(speed: 0, steps: 800, km: 0.6, elapsed: 600)
        let existing = [session(steps: 800, km: 0.6, source: .backfill)]
        XCTAssertNil(
            SessionRecorder.backfillSession(from: lastRecord, existing: existing, now: at(700)))
    }

    func testBackfillCreatedWhenTotalsDiffer() {
        let lastRecord = status(speed: 0, steps: 1500, km: 1.2, elapsed: 900)
        let s = SessionRecorder.backfillSession(
            from: lastRecord, existing: [session(steps: 800, km: 0.6)], now: at(700))
        XCTAssertEqual(s?.steps, 1500)
        XCTAssertEqual(s?.source, .backfill)
        XCTAssertEqual(s?.durationSec, 900)
        XCTAssertEqual(s?.maxSpeedKmh, 0)  // unknown for backfill -> honest sentinel
    }

    func testBackfillCreatedWhenNoHistory() {
        let lastRecord = status(speed: 0, steps: 1500, km: 1.2, elapsed: 900)
        let s = SessionRecorder.backfillSession(from: lastRecord, existing: [], now: at(700))
        XCTAssertEqual(s?.steps, 1500)
    }

    func testBackfillSkippedForEmptyRecord() {
        let lastRecord = status(speed: 0, steps: 0, km: 0, elapsed: 0)
        XCTAssertNil(SessionRecorder.backfillSession(from: lastRecord, existing: [], now: at(700)))
    }

    func testActiveTotalsReflectsRunningSession() {
        var recorder = SessionRecorder(idleTimeout: 30)
        _ = recorder.ingest(status(speed: 3, steps: 100, km: 0.1, elapsed: 60), at: at(0))
        _ = recorder.ingest(status(speed: 3, steps: 500, km: 0.4, elapsed: 300), at: at(240))
        let totals = recorder.activeTotals
        XCTAssertEqual(totals?.steps, 500)
        XCTAssertEqual(totals?.distanceKm ?? 0, 0.4, accuracy: 0.001)
        XCTAssertEqual(totals?.durationSec, 240)
    }

    func testActiveTotalsNilWhenNoSession() {
        let recorder = SessionRecorder(idleTimeout: 30)
        XCTAssertNil(recorder.activeTotals)
    }

    func testActiveTotalsSurvivesBeltZeroingOnStop() {
        var recorder = SessionRecorder(idleTimeout: 30)
        _ = recorder.ingest(status(speed: 3, steps: 500, km: 0.4, elapsed: 300), at: at(0))
        // belt zeroes its live counters on stop
        _ = recorder.ingest(status(speed: 0, steps: 0, km: 0, elapsed: 0), at: at(10))
        XCTAssertEqual(recorder.activeTotals?.steps, 500)  // peak retained
    }

    func testFlushFinalizesActiveImmediately() {
        var recorder = SessionRecorder(idleTimeout: 30)
        _ = recorder.ingest(status(speed: 3, steps: 500, km: 0.4, elapsed: 300), at: at(0))
        _ = recorder.ingest(status(speed: 0, steps: 500, km: 0.4, elapsed: 300), at: at(5))
        let done = recorder.flush()
        XCTAssertEqual(done?.steps, 500)
        XCTAssertNil(recorder.activeTotals)  // cleared
    }

    func testFlushReturnsNilWhenNoActive() {
        var recorder = SessionRecorder(idleTimeout: 30)
        XCTAssertNil(recorder.flush())
    }

    func testBeltResetWithinTimeoutStartsNewSession() {
        var recorder = SessionRecorder(idleTimeout: 30)
        // Run 1 reaches 500 steps.
        _ = recorder.ingest(status(speed: 3, steps: 500, km: 0.4, elapsed: 300), at: at(0))
        // Belt stops and zeroes its counter (still within the idle timeout).
        _ = recorder.ingest(status(speed: 0, steps: 0, km: 0, elapsed: 0), at: at(10))
        // Run 2 starts, counting up from 0 — a drop finalises run 1.
        let finished = recorder.ingest(
            status(speed: 3, steps: 50, km: 0.05, elapsed: 30), at: at(20))
        XCTAssertEqual(finished?.steps, 500)  // run 1 saved, not dropped
        // Run 2 is tracked independently (not masked by run 1's larger count).
        _ = recorder.ingest(status(speed: 3, steps: 300, km: 0.25, elapsed: 180), at: at(120))
        XCTAssertEqual(recorder.activeTotals?.steps, 300)
        let done = recorder.flush()
        XCTAssertEqual(done?.steps, 300)  // run 2 saved with its own count
    }
}
