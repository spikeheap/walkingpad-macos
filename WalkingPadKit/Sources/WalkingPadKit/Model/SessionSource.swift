public enum SessionSource: String, Codable, Sendable {
    case live       // recorded in real time
    case backfill   // reconstructed from the belt's stored last-run record
}
