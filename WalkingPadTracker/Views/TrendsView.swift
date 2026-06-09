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
            .chartYAxis { AxisMarks(position: .leading) }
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

    // A fixed recent window aligned to whole buckets, ending at the END of the
    // current bucket so the latest bar fits inside the plot (rather than spilling
    // a full unit past the right edge): last 30 days / 12 weeks / 12 months.
    private var xDomain: ClosedRange<Date> {
        let cal = Calendar.current
        let now = Date()
        switch period {
        case .day:
            let start = cal.startOfDay(for: now)
            let end = cal.date(byAdding: .day, value: 1, to: start) ?? now
            return (cal.date(byAdding: .day, value: -29, to: start) ?? now)...end
        case .week:
            let start = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            let end = cal.date(byAdding: .weekOfYear, value: 1, to: start) ?? now
            return (cal.date(byAdding: .weekOfYear, value: -11, to: start) ?? now)...end
        case .month:
            let start = cal.dateInterval(of: .month, for: now)?.start ?? now
            let end = cal.date(byAdding: .month, value: 1, to: start) ?? now
            return (cal.date(byAdding: .month, value: -11, to: start) ?? now)...end
        }
    }
}
