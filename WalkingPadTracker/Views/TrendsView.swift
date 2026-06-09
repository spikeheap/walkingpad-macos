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
            .chartXScale(domain: xDomain)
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

    // A fixed recent window so a single day's data shows as one correctly-sized bar
    // (not one giant bar filling the plot), and the periods read differently as data
    // accumulates: last 30 days / 12 weeks / 12 months.
    private var xDomain: ClosedRange<Date> {
        let cal = Calendar.current
        let now = Date()
        switch period {
        case .day:
            let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) ?? now
            let start = cal.date(byAdding: .day, value: -30, to: end) ?? now
            return start...end
        case .week:
            let start = cal.date(byAdding: .weekOfYear, value: -12, to: now) ?? now
            return start...now
        case .month:
            let start = cal.date(byAdding: .month, value: -12, to: now) ?? now
            return start...now
        }
    }
}
