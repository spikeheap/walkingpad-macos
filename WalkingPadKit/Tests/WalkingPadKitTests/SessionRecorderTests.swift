import XCTest
@testable import WalkingPadKit

final class SessionRecorderTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)
    private func at(_ sec: Int) -> Date { t0.addingTimeInterval(TimeInterval(sec)) }
    private func status(speed: Double, steps: Int, km: Double, elapsed: Int) -> BeltStatus {
        BeltStatus(state: speed > 0 ? .running : .standby, mode: .manual,
                   speedKmh: speed, elapsed: TimeInterval(elapsed), distanceKm: km, steps: steps)
    }

    func testEmitsSessionAfterIdleTimeout() {
        var recorder = SessionRecorder(idleTimeout: 30)
        var emitted: [RecordedSession] = []
        let events: [(BeltStatus, Date)] = [
            (status(speed: 0, steps: 0, km: 0, elapsed: 0), at(0)),
            (status(speed: 3, steps: 100, km: 0.1, elapsed: 60), at(60)),
            (status(speed: 3, steps: 600, km: 0.5, elapsed: 360), at(360)),
            (status(speed: 0, steps: 600, km: 0.5, elapsed: 360), at(370)),   // stopped
            (status(speed: 0, steps: 600, km: 0.5, elapsed: 360), at(401)),   // 31s idle -> emit
        ]
        for (s, t) in events { if let done = recorder.ingest(s, at: t) { emitted.append(done) } }

        XCTAssertEqual(emitted.count, 1)
        XCTAssertEqual(emitted[0].steps, 600)
        XCTAssertEqual(emitted[0].distanceKm, 0.5, accuracy: 0.001)
        XCTAssertEqual(emitted[0].start, at(60))   // first moving sample
        XCTAssertEqual(emitted[0].source, .live)
    }

    func testNoEmitWhileStillWithinTimeout() {
        var recorder = SessionRecorder(idleTimeout: 30)
        _ = recorder.ingest(status(speed: 3, steps: 100, km: 0.1, elapsed: 60), at: at(0))
        let r = recorder.ingest(status(speed: 0, steps: 100, km: 0.1, elapsed: 60), at: at(20))
        XCTAssertNil(r)   // only 20s idle
    }

    func testResumingBeforeTimeoutKeepsOneSession() {
        var recorder = SessionRecorder(idleTimeout: 30)
        _ = recorder.ingest(status(speed: 3, steps: 100, km: 0.1, elapsed: 60), at: at(0))
        _ = recorder.ingest(status(speed: 0, steps: 100, km: 0.1, elapsed: 60), at: at(10))
        _ = recorder.ingest(status(speed: 3, steps: 300, km: 0.3, elapsed: 180), at: at(20)) // resumed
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
}
