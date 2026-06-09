import SwiftData
import SwiftUI
import WalkingPadKit

struct HistoryView: View {
    @Query(sort: \WalkingSession.start, order: .reverse) private var sessions: [WalkingSession]

    var body: some View {
        Table(sessions) {
            TableColumn("Date") { (session: WalkingSession) in
                Text(session.start.formatted(date: .abbreviated, time: .shortened))
            }
            TableColumn("Steps") { (session: WalkingSession) in
                Text("\(session.steps)")
            }
            TableColumn("Distance") { (session: WalkingSession) in
                Text("\(session.distanceKm.formatted(.number.precision(.fractionLength(2)))) km")
            }
            TableColumn("Duration") { (session: WalkingSession) in
                Text("\(session.durationSec / 60) min")
            }
            TableColumn("Source") { (session: WalkingSession) in
                Text(session.source.rawValue)
            }
        }
    }
}
