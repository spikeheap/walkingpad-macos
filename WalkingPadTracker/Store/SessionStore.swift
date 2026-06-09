import Foundation
import SwiftData
import WalkingPadKit

@MainActor
final class SessionStore {
    let container: ModelContainer

    init(inMemory: Bool = false) {
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        do {
            container = try ModelContainer(for: WalkingSession.self, configurations: config)
        } catch {
            fatalError("Failed to create WalkingSession ModelContainer: \(error)")
        }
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

    func mostRecent() -> RecordedSession? {
        guard let m = allSessions().first else { return nil }
        return RecordedSession(
            start: m.start, end: m.end, durationSec: m.durationSec, steps: m.steps,
            distanceKm: m.distanceKm, avgSpeedKmh: m.avgSpeedKmh, maxSpeedKmh: m.maxSpeedKmh,
            source: m.source)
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
