import Foundation

public enum StatusDecoder {
    // Each distance count = 10 m (WiLink protocol). Confirmed correct against the
    // belt's own display on a WalkingPad Pro A1.
    private static let distanceUnitMetres = 10.0

    public static func decode(_ bytes: [UInt8]) -> BeltStatus? {
        guard bytes.count >= 17, bytes[0] == 0xF8, bytes[1] == 0xA2 else { return nil }

        func be3(_ i: Int) -> Int {
            (Int(bytes[i]) << 16) | (Int(bytes[i + 1]) << 8) | Int(bytes[i + 2])
        }

        let state: BeltState
        switch bytes[2] {
        case 0: state = .standby
        case 1: state = .starting
        case 2: state = .running
        case 3: state = .stopping
        default: state = .unknown(bytes[2])
        }

        let mode = BeltMode(rawValue: bytes[4]) ?? .manual
        let speedKmh = Double(bytes[3]) / 10.0
        let elapsed = TimeInterval(be3(5))
        let distanceKm = Double(be3(8)) * distanceUnitMetres / 1000.0
        let steps = be3(11)

        return BeltStatus(
            state: state, mode: mode, speedKmh: speedKmh,
            elapsed: elapsed, distanceKm: distanceKm, steps: steps)
    }

    /// Decodes the belt's stored last-run record (sent in reply to the
    /// request-last-record command). This is a distinct frame — header `0xF8 0xA7`
    /// with fields at different offsets than the live status: time `[8..10]`,
    /// distance `[11..13]`, steps `[14..16]`. Used to backfill a walk done with the
    /// app closed; state/speed/mode are not meaningful here.
    public static func decodeLastRecord(_ bytes: [UInt8]) -> BeltStatus? {
        guard bytes.count >= 17, bytes[0] == 0xF8, bytes[1] == 0xA7 else { return nil }

        func be3(_ i: Int) -> Int {
            (Int(bytes[i]) << 16) | (Int(bytes[i + 1]) << 8) | Int(bytes[i + 2])
        }

        return BeltStatus(
            state: .standby, mode: .manual, speedKmh: 0,
            elapsed: TimeInterval(be3(8)),
            distanceKm: Double(be3(11)) * distanceUnitMetres / 1000.0,
            steps: be3(14))
    }
}
