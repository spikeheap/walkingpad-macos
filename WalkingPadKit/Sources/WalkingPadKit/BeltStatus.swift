public import Foundation

public enum BeltState: Sendable, Equatable {
    case standby, starting, running, stopping
    case unknown(UInt8)
}

public enum BeltMode: UInt8, Sendable, Equatable {
    case auto = 0
    case manual = 1
    case standby = 2
}

/// A single decoded snapshot from the belt's status notification.
public struct BeltStatus: Sendable, Equatable {
    public var state: BeltState
    public var mode: BeltMode
    public var speedKmh: Double  // current belt speed
    public var elapsed: TimeInterval  // seconds the belt reports for the current run
    public var distanceKm: Double
    public var steps: Int

    public init(
        state: BeltState, mode: BeltMode, speedKmh: Double,
        elapsed: TimeInterval, distanceKm: Double, steps: Int
    ) {
        self.state = state
        self.mode = mode
        self.speedKmh = speedKmh
        self.elapsed = elapsed
        self.distanceKm = distanceKm
        self.steps = steps
    }

    public var isMoving: Bool { speedKmh > 0 }

    /// True once the belt has accepted a start: counting down (still 0 km/h),
    /// running, or moving. Sending another start after this risks a double start
    /// or the belt treating it as a stop.
    public var isStartAcknowledged: Bool {
        switch state {
        case .starting, .running: true
        default: isMoving
        }
    }
}
