public import Foundation

/// Service thresholds. Defaults follow KingSmith guidance: lubricate every ~30 hours
/// of use or ~90 days, whichever comes first.
public struct MaintenancePolicy: Sendable, Equatable {
    public var maxHours: Double
    public var maxDays: Int

    public init(maxHours: Double = 30, maxDays: Int = 90) {
        self.maxHours = maxHours
        self.maxDays = maxDays
    }

    public static let `default` = MaintenancePolicy()
}

public struct MaintenanceStatus: Sendable, Equatable {
    public let usedHours: Double
    public let daysSinceService: Int
    public let hoursDue: Bool
    public let daysDue: Bool

    public var isDue: Bool { hoursDue || daysDue }

    public init(usedHours: Double, daysSinceService: Int, hoursDue: Bool, daysDue: Bool) {
        self.usedHours = usedHours
        self.daysSinceService = daysSinceService
        self.hoursDue = hoursDue
        self.daysDue = daysDue
    }
}

public enum Maintenance {
    /// Service status since `lastServiced`. Only sessions starting on/after
    /// `lastServiced` count toward run-time.
    public static func status(
        sessions: [SessionTotals], lastServiced: Date, now: Date,
        calendar: Calendar, policy: MaintenancePolicy = .default
    ) -> MaintenanceStatus {
        let usedSeconds =
            sessions
            .filter { $0.start >= lastServiced }
            .reduce(0) { $0 + $1.durationSec }
        let usedHours = Double(usedSeconds) / 3600.0
        let rawDays = calendar.dateComponents([.day], from: lastServiced, to: now).day ?? 0
        let days = max(0, rawDays)
        return MaintenanceStatus(
            usedHours: usedHours,
            daysSinceService: days,
            hoursDue: usedHours >= policy.maxHours,
            daysDue: days >= policy.maxDays)
    }
}
