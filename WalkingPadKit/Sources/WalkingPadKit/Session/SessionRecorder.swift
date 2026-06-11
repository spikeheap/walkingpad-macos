public import Foundation

public struct RecordedSession: Sendable, Equatable {
    public let start: Date
    public let end: Date
    public let durationSec: Int
    public let steps: Int
    public let distanceKm: Double
    public let avgSpeedKmh: Double
    public let maxSpeedKmh: Double
    public let source: SessionSource

    public init(
        start: Date, end: Date, durationSec: Int, steps: Int,
        distanceKm: Double, avgSpeedKmh: Double, maxSpeedKmh: Double,
        source: SessionSource
    ) {
        self.start = start
        self.end = end
        self.durationSec = durationSec
        self.steps = steps
        self.distanceKm = distanceKm
        self.avgSpeedKmh = avgSpeedKmh
        self.maxSpeedKmh = maxSpeedKmh
        self.source = source
    }
}

/// A snapshot of the in-progress session's running totals (for live display).
public struct ActiveTotals: Sendable, Equatable {
    public let start: Date
    public let steps: Int
    public let distanceKm: Double
    public let durationSec: Int
    public let maxSpeedKmh: Double

    public init(
        start: Date, steps: Int, distanceKm: Double, durationSec: Int, maxSpeedKmh: Double
    ) {
        self.start = start
        self.steps = steps
        self.distanceKm = distanceKm
        self.durationSec = durationSec
        self.maxSpeedKmh = maxSpeedKmh
    }
}

/// Pure state machine. Feed it status snapshots with timestamps; it returns a
/// finished session exactly once, when the belt has been idle for `idleTimeout`.
public struct SessionRecorder {
    public let idleTimeout: TimeInterval

    private struct Active {
        var start: Date
        var lastMoving: Date  // timestamp of the last moving sample
        var idleSince: Date?  // timestamp of the first non-moving sample after a moving run
        var steps: Int
        var distanceKm: Double
        var maxSpeedKmh: Double
    }
    private var active: Active?

    public init(idleTimeout: TimeInterval) { self.idleTimeout = idleTimeout }

    public mutating func ingest(_ status: BeltStatus, at now: Date) -> RecordedSession? {
        if status.isMoving {
            guard active != nil else {
                active = Self.newActive(from: status, at: now)
                return nil
            }
            // The belt zeroes its counter on stop, so a drop in reported steps means
            // a NEW run started — finalise the previous session and begin a new one.
            if status.steps < active!.steps {
                let finished = Self.finalize(active!)
                active = Self.newActive(from: status, at: now)
                return finished
            }
            active!.lastMoving = now
            active!.idleSince = nil  // resumed — reset idle clock
            active!.steps = max(active!.steps, status.steps)
            active!.distanceKm = max(active!.distanceKm, status.distanceKm)
            active!.maxSpeedKmh = max(active!.maxSpeedKmh, status.speedKmh)
            return nil
        }

        // Not moving: keep latest totals, check the idle timeout.
        guard var a = active else { return nil }
        a.steps = max(a.steps, status.steps)
        a.distanceKm = max(a.distanceKm, status.distanceKm)
        if a.idleSince == nil { a.idleSince = now }
        active = a

        let idleStart = a.idleSince!
        guard now.timeIntervalSince(idleStart) >= idleTimeout else { return nil }

        active = nil
        return Self.finalize(a)
    }

    /// The in-progress session's running totals, or nil when no session is active.
    /// Survives the belt zeroing its live counters on stop (totals are max-tracked).
    public var activeTotals: ActiveTotals? {
        guard let a = active else { return nil }
        return ActiveTotals(
            start: a.start, steps: a.steps, distanceKm: a.distanceKm,
            durationSec: max(0, Int(a.lastMoving.timeIntervalSince(a.start))),
            maxSpeedKmh: a.maxSpeedKmh)
    }

    /// Finalise the active session immediately (e.g. on explicit stop or app quit),
    /// bypassing the idle timeout. Returns nil when no session is active.
    public mutating func flush() -> RecordedSession? {
        guard let a = active else { return nil }
        active = nil
        return Self.finalize(a)
    }

    private static func newActive(from status: BeltStatus, at now: Date) -> Active {
        Active(
            start: now, lastMoving: now, idleSince: nil,
            steps: status.steps, distanceKm: status.distanceKm, maxSpeedKmh: status.speedKmh)
    }

    private static func finalize(_ a: Active) -> RecordedSession {
        let duration = max(1, Int(a.lastMoving.timeIntervalSince(a.start)))
        let avg = a.distanceKm / (Double(duration) / 3600.0)
        return RecordedSession(
            start: a.start, end: a.lastMoving, durationSec: duration,
            steps: a.steps, distanceKm: a.distanceKm,
            avgSpeedKmh: a.distanceKm > 0 ? avg : 0,
            maxSpeedKmh: a.maxSpeedKmh, source: .live)
    }
}

extension SessionRecorder {
    /// Builds a backfilled session from the belt's stored last-run record, unless it's
    /// empty or already represented in `existing` (matched on steps + distance).
    ///
    /// The belt re-reports the *same* last-run record on every reconnect, so the check
    /// must compare against all known sessions — not just the most recent. Checking only
    /// the latest session let a belt whose last run wasn't the newest stored session
    /// duplicate that run on every connect.
    public static func backfillSession(
        from record: BeltStatus,
        existing: [RecordedSession],
        now: Date
    ) -> RecordedSession? {
        guard record.steps > 0 else { return nil }
        let alreadyRecorded = existing.contains {
            $0.steps == record.steps && abs($0.distanceKm - record.distanceKm) < 0.005
        }
        if alreadyRecorded { return nil }

        let duration = max(1, Int(record.elapsed))
        let end = now
        let start = end.addingTimeInterval(-record.elapsed)
        let avg = record.distanceKm > 0 ? record.distanceKm / (Double(duration) / 3600.0) : 0
        // The belt's stored record carries no peak speed, so max is unknown for a
        // backfilled session — use 0 as an honest sentinel (UI renders it as "—").
        return RecordedSession(
            start: start, end: end, durationSec: duration,
            steps: record.steps, distanceKm: record.distanceKm,
            avgSpeedKmh: avg, maxSpeedKmh: 0, source: .backfill)
    }
}
