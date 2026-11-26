import XCTest

@testable import WalkingPadKit

final class BeltStatusTests: XCTestCase {
    private func status(_ state: BeltState, speed: Double = 0) -> BeltStatus {
        BeltStatus(state: state, mode: .manual, speedKmh: speed, elapsed: 0, distanceKm: 0, steps: 0)
    }

    func testStandbyIsNotStartAcknowledged() {
        XCTAssertFalse(status(.standby).isStartAcknowledged)
    }

    func testCountdownIsStartAcknowledged() {
        // The belt counts down at 0 km/h before moving; a resend here is a second start.
        XCTAssertTrue(status(.starting).isStartAcknowledged)
    }

    func testRunningIsStartAcknowledged() {
        XCTAssertTrue(status(.running, speed: 2).isStartAcknowledged)
    }

    func testAnyMovementIsStartAcknowledged() {
        XCTAssertTrue(status(.unknown(9), speed: 1).isStartAcknowledged)
    }
}
