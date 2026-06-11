import Foundation
import SwiftData
import WalkingPadKit

@MainActor
final class SessionStore {
    let container: ModelContainer

    init(inMemory: Bool = false) {
        let config =
            inMemory
            ? ModelConfiguration(isStoredInMemoryOnly: true)
            : ModelConfiguration(url: Self.storeURL)
        do {
            container = try ModelContainer(for: WalkingSession.self, configurations: config)
        } catch {
            fatalError("Failed to create WalkingSession ModelContainer: \(error)")
        }
    }

    // An app-owned, stable on-disk location so data persists across runs and
    // upgrades (rather than the generic shared `default.store`).
    private static var storeURL: URL {
        let dir = URL.applicationSupportDirectory.appending(path: "WalkingPadTracker")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appending(path: "WalkingPad.store")
    }

    var context: ModelContext { container.mainContext }

    func insert(_ session: RecordedSession) {
        context.insert(
            WalkingSession(
                start: session.start, end: session.end, durationSec: session.durationSec,
                steps: session.steps, distanceKm: session.distanceKm,
                avgSpeedKmh: session.avgSpeedKmh, maxSpeedKmh: session.maxSpeedKmh,
                source: session.source))
        do {
            try context.save()
        } catch {
            NSLog("Failed to save WalkingSession: \(error)")
        }
    }

    func allSessions() -> [WalkingSession] {
        let descriptor = FetchDescriptor<WalkingSession>(
            sortBy: [SortDescriptor(\.start, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    /// The most recent sessions (newest first), capped so backfill dedup can scan recent
    /// history cheaply without loading the whole store.
    func recentSessions(limit: Int = 100) -> [RecordedSession] {
        allSessions().prefix(limit).map {
            RecordedSession(
                start: $0.start, end: $0.end, durationSec: $0.durationSec, steps: $0.steps,
                distanceKm: $0.distanceKm, avgSpeedKmh: $0.avgSpeedKmh,
                maxSpeedKmh: $0.maxSpeedKmh, source: $0.source)
        }
    }

    func totals(by period: Period, calendar: Calendar = .current) -> [PeriodTotals] {
        let totals = allSessions().map {
            SessionTotals(
                start: $0.start, steps: $0.steps, distanceKm: $0.distanceKm,
                durationSec: $0.durationSec)
        }
        return Aggregation.rollup(totals, by: period, calendar: calendar)
    }
}
