import Charts
import SwiftUI
import WalkingPadKit

struct TrendsView: View {
    let store: SessionStore
    @State private var period: Period = .day

    private var buckets: [PeriodTotals] {
        let all = store.totals(by: period)
        let limit = period == .day ? 30 : 12  // keep the most recent window readable
        return Array(all.suffix(limit))
    }

    var body: some View {
        VStack {
            Picker("Period", selection: $period) {
                Text("Day").tag(Period.day)
                Text("Week").tag(Period.week)
                Text("Month").tag(Period.month)
            }
            .pickerStyle(.segmented)
            .frame(width: 280)

            Chart(buckets) { bucket in
                BarMark(
                    x: .value("Period", bucket.bucketStart, unit: chartUnit),
                    y: .value("Steps", bucket.steps))
            }
            .frame(minHeight: 280)
        }
        .padding()
    }

    private var chartUnit: Calendar.Component {
        switch period {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        }
    }
}
