import Foundation
import WalkingPadKit

/// Reads/writes the belt-service state in UserDefaults and computes service status.
@MainActor
enum MaintenanceTracker {
    static let recommendedHours = 30.0
    static let recommendedDays = 90

    private static let lastServicedKey = "maintenanceLastServiced"
    private static let maxHoursKey = "maintenanceMaxHours"
    private static let maxDaysKey = "maintenanceMaxDays"
    private static let notifiedKey = "maintenanceNotified"

    static var policy: MaintenancePolicy {
        let hours = UserDefaults.standard.double(forKey: maxHoursKey)
        let days = UserDefaults.standard.integer(forKey: maxDaysKey)
        return MaintenancePolicy(
            maxHours: hours > 0 ? hours : recommendedHours,
            maxDays: days > 0 ? days : recommendedDays)
    }

    /// The last service date, or the earliest recorded session (so the counter
    /// reflects tracked usage) when the belt has never been marked serviced.
    static func lastServiced(store: SessionStore) -> Date {
        let stored = UserDefaults.standard.double(forKey: lastServicedKey)
        if stored > 0 { return Date(timeIntervalSince1970: stored) }
        return store.allSessions().last?.start ?? Date()
    }

    static func status(store: SessionStore, now: Date = Date()) -> MaintenanceStatus {
        let sessions = store.allSessions().map {
            SessionTotals(
                start: $0.start, steps: $0.steps, distanceKm: $0.distanceKm,
                durationSec: $0.durationSec)
        }
        return Maintenance.status(
            sessions: sessions, lastServiced: lastServiced(store: store), now: now,
            calendar: .current, policy: policy)
    }

    static func markServiced() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastServicedKey)
        UserDefaults.standard.set(false, forKey: notifiedKey)
    }

    /// Fire one notification when the belt becomes due; re-armed by `markServiced()`.
    static func notifyIfDue(store: SessionStore) {
        guard status(store: store).isDue,
            !UserDefaults.standard.bool(forKey: notifiedKey)
        else { return }
        NotificationService.notify(
            title: "Time to service the belt",
            body: "Lubricate the running deck, then tap Mark as serviced in Settings.")
        UserDefaults.standard.set(true, forKey: notifiedKey)
    }
}
