import XCTest
@testable import WalkingPadKit

final class CommandTests: XCTestCase {
    func testChecksumIsSumOfPayloadMod256() {
        // 0xA2 + 0x01 + 0x1E = 0xC1
        XCTAssertEqual(Command.checksum([0xA2, 0x01, 0x1E]), 0xC1)
    }

    func testChecksumWrapsAbove255() {
        // 0xFF + 0xFF = 0x1FE -> 0x1FE % 256 = 0xFE
        XCTAssertEqual(Command.checksum([0xFF, 0xFF]), 0xFE)
    }

    func testStartFrame() {
        XCTAssertEqual(Command.start.bytes, [0xF7, 0xA2, 0x04, 0x01, 0xA7, 0xFD])
    }

    func testStopFrameIsSpeedZero() {
        XCTAssertEqual(Command.stop.bytes, [0xF7, 0xA2, 0x01, 0x00, 0xA3, 0xFD])
    }

    func testSetSpeedEncodesKmhTimesTen() {
        // 3.0 km/h -> 30 -> 0x1E ; checksum 0xA2+0x01+0x1E = 0xC1
        XCTAssertEqual(Command.setSpeed(kmh: 3.0).bytes, [0xF7, 0xA2, 0x01, 0x1E, 0xC1, 0xFD])
    }

    func testSetSpeedClampsToRange() {
        XCTAssertEqual(Command.setSpeed(kmh: 9.0).bytes[3], 60)  // capped at 6.0 km/h
        XCTAssertEqual(Command.setSpeed(kmh: 0.1).bytes[3], 5)   // floored at 0.5 km/h
    }

    func testSetModeFrame() {
        // mode manual = 1 ; checksum 0xA2+0x02+0x01 = 0xA5
        XCTAssertEqual(Command.setMode(.manual).bytes, [0xF7, 0xA2, 0x02, 0x01, 0xA5, 0xFD])
    }

    func testRequestStatusFrame() {
        // 0xA2+0x00+0x00 = 0xA2
        XCTAssertEqual(Command.requestStatus.bytes, [0xF7, 0xA2, 0x00, 0x00, 0xA2, 0xFD])
    }

    func testRequestLastRecordFrame() {
        // 0xA7+0xAA+0xFF = 0x250 % 256 = 0x50
        XCTAssertEqual(Command.requestLastRecord.bytes, [0xF7, 0xA7, 0xAA, 0xFF, 0x50, 0xFD])
    }
}
