import Combine
import Foundation
import WalkingPadKit

@MainActor
final class TrendsViewModel: ObservableObject {
    @Published var period: Period = .day
    private let store: SessionStore

    init(store: SessionStore) { self.store = store }

    func buckets() -> [PeriodTotals] {
        let all = store.totals(by: period)
        let limit = period == .day ? 30 : 12  // keep the most recent window readable
        return Array(all.suffix(limit))
    }
}
