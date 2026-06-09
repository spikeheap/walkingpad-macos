/// A source of belt status snapshots. The real implementation is the CoreBluetooth
/// controller in the app target; tests use a scripted in-memory stream.
public protocol BeltStatusStream: Sendable {
    /// An async sequence of decoded status snapshots.
    var statuses: AsyncStream<BeltStatus> { get }
    /// Ask the belt for its stored last-run record (used for backfill on connect).
    func requestLastRecord() async -> BeltStatus?
}
