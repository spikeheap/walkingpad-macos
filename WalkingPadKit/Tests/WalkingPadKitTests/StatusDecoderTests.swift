import XCTest

@testable import WalkingPadKit

final class StatusDecoderTests: XCTestCase {
    // Frame layout (indices): 0:0xF8 1:0xA2 2:state 3:speed 4:mode
    // 5..7:time(BE) 8..10:dist(BE) 11..13:steps(BE) 14:appSpeed 15:?? 16:button ...
    private func sampleFrame(
        state: UInt8, speed: UInt8, mode: UInt8,
        time: Int, dist: Int, steps: Int
    ) -> [UInt8] {
        func be3(_ v: Int) -> [UInt8] {
            [UInt8((v >> 16) & 0xFF), UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF)]
        }
        return [0xF8, 0xA2, state, speed, mode] + be3(time) + be3(dist) + be3(steps) + [
            speed, 0x00, 0x00,
        ]
    }

    func testRejectsNonStatusFrame() {
        XCTAssertNil(StatusDecoder.decode([0xF7, 0xA2, 0x00]))
    }

    func testRejectsTooShortFrame() {
        XCTAssertNil(StatusDecoder.decode([0xF8, 0xA2, 0x02]))
    }

    func testDecodesRunningStatus() {
        let frame = sampleFrame(state: 2, speed: 30, mode: 1, time: 600, dist: 250, steps: 540)
        let s = StatusDecoder.decode(frame)
        XCTAssertEqual(s?.speedKmh, 3.0)
        XCTAssertEqual(s?.mode, .manual)
        XCTAssertEqual(s?.elapsed, 600)
        XCTAssertEqual(s?.distanceKm, 2.5)  // 250 * 10m = 2500m = 2.5km
        XCTAssertEqual(s?.steps, 540)
        XCTAssertEqual(s?.state, .running)
    }

    func testDecodesStandbyAsIdle() {
        let frame = sampleFrame(state: 0, speed: 0, mode: 2, time: 0, dist: 0, steps: 0)
        XCTAssertEqual(StatusDecoder.decode(frame)?.state, .standby)
        XCTAssertEqual(StatusDecoder.decode(frame)?.isMoving, false)
    }

    func testRejectsWrongSecondMagicByte() {
        var frame = sampleFrame(state: 2, speed: 30, mode: 1, time: 600, dist: 250, steps: 540)
        frame[1] = 0x00  // valid length and first byte, but wrong second magic byte
        XCTAssertNil(StatusDecoder.decode(frame))
    }

    func testDecodesUnrecognisedStateAsUnknown() {
        let frame = sampleFrame(state: 0xFF, speed: 0, mode: 1, time: 0, dist: 0, steps: 0)
        XCTAssertEqual(StatusDecoder.decode(frame)?.state, .unknown(0xFF))
    }

    func testUnrecognisedModeFallsBackToManual() {
        let frame = sampleFrame(state: 2, speed: 30, mode: 0xAA, time: 0, dist: 0, steps: 0)
        XCTAssertEqual(StatusDecoder.decode(frame)?.mode, .manual)
    }

    // Last-run record frame: 0:0xF8 1:0xA7 2..7:? 8..10:time 11..13:dist 14..16:steps
    private func lastRecordFrame(time: Int, dist: Int, steps: Int) -> [UInt8] {
        func be3(_ v: Int) -> [UInt8] {
            [UInt8((v >> 16) & 0xFF), UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF)]
        }
        return [0xF8, 0xA7, 0, 0, 0, 0, 0, 0] + be3(time) + be3(dist) + be3(steps)
    }

    func testDecodesLastRecord() {
        let frame = lastRecordFrame(time: 900, dist: 1200, steps: 1500)
        let record = StatusDecoder.decodeLastRecord(frame)
        XCTAssertEqual(record?.steps, 1500)
        XCTAssertEqual(record?.elapsed, 900)
        XCTAssertEqual(record?.distanceKm ?? 0, 12.0, accuracy: 0.001)  // 1200 * 10m
    }

    func testDecodeLastRecordRejectsLiveStatusFrame() {
        let live = sampleFrame(state: 2, speed: 30, mode: 1, time: 600, dist: 250, steps: 540)
        XCTAssertNil(StatusDecoder.decodeLastRecord(live))  // 0xA2, not 0xA7
    }

    func testDecodeLastRecordRejectsTooShort() {
        XCTAssertNil(StatusDecoder.decodeLastRecord([0xF8, 0xA7, 0x00]))
    }
}
