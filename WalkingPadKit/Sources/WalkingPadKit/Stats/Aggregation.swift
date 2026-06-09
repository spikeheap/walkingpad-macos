public import Foundation

/// Minimal, model-agnostic view of a session, so stats stay testable
/// without SwiftData. Map `WalkingSession` -> `SessionTotals` at the call site.
public struct SessionTotals: Sendable, Equatable {
    public let start: Date
    public let steps: Int
    public let distanceKm: Double
    public let durationSec: Int
    public init(start: Date, steps: Int, distanceKm: Double, durationSec: Int) {
        self.start = start
        self.steps = steps
        self.distanceKm = distanceKm
        self.durationSec = durationSec
    }
}

public struct PeriodTotals: Sendable, Equatable, Identifiable {
    public let bucketStart: Date
    public let steps: Int
    public let distanceKm: Double
    public let durationSec: Int
    public var id: Date { bucketStart }

    public init(bucketStart: Date, steps: Int, distanceKm: Double, durationSec: Int) {
        self.bucketStart = bucketStart; self.steps = steps
        self.distanceKm = distanceKm; self.durationSec = durationSec
    }
}

public enum Aggregation {
    public static func rollup(
        _ sessions: [SessionTotals], by period: Period,
        calendar: Calendar
    ) -> [PeriodTotals] {
        let grouped = Dictionary(grouping: sessions) {
            period.bucket(for: $0.start, calendar: calendar)
        }
        return grouped.map { bucket, items in
            PeriodTotals(
                bucketStart: bucket,
                steps: items.reduce(0) { $0 + $1.steps },
                distanceKm: items.reduce(0) { $0 + $1.distanceKm },
                durationSec: items.reduce(0) { $0 + $1.durationSec }
            )
        }
        .sorted { $0.bucketStart < $1.bucketStart }
    }
}
