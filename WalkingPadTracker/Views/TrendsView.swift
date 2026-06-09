import Charts
import SwiftUI
import WalkingPadKit

struct TrendsView: View {
    @StateObject private var viewModel: TrendsViewModel

    init(store: SessionStore) {
        _viewModel = StateObject(wrappedValue: TrendsViewModel(store: store))
    }

    var body: some View {
        VStack {
            Picker("Period", selection: $viewModel.period) {
                Text("Day").tag(Period.day)
                Text("Week").tag(Period.week)
                Text("Month").tag(Period.month)
            }
            .pickerStyle(.segmented)
            .frame(width: 280)

            Chart(viewModel.buckets()) { bucket in
                BarMark(
                    x: .value("Period", bucket.bucketStart, unit: chartUnit),
                    y: .value("Steps", bucket.steps))
            }
            .frame(minHeight: 280)
        }
        .padding()
    }

    private var chartUnit: Calendar.Component {
        switch viewModel.period {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        }
    }
}
