/// An encoded BLE command frame for the WalkingPad WiLink protocol.
public struct Command: Equatable, Sendable {
    public let bytes: [UInt8]

    private init(bytes: [UInt8]) { self.bytes = bytes }

    /// Sum of the given payload bytes, modulo 256.
    static func checksum(_ payload: [UInt8]) -> UInt8 {
        UInt8(payload.reduce(0) { $0 + Int($1) } % 256)
    }

    /// Builds a standard `[0xF7, ...payload, checksum, 0xFD]` frame.
    private static func frame(_ payload: [UInt8]) -> Command {
        Command(bytes: [0xF7] + payload + [checksum(payload), 0xFD])
    }

    public static let start = frame([0xA2, 0x04, 0x01])
    public static let stop = frame([0xA2, 0x01, 0x00])
    public static let requestStatus = frame([0xA2, 0x00, 0x00])
    public static let requestLastRecord = frame([0xA7, 0xAA, 0xFF])

    public static func setSpeed(kmh: Double) -> Command {
        let clamped = min(6.0, max(0.5, kmh))
        let value = UInt8((clamped * 10).rounded())
        return frame([0xA2, 0x01, value])
    }

    public static func setMode(_ mode: BeltMode) -> Command {
        frame([0xA2, 0x02, mode.rawValue])
    }
}
