import SwiftUI
import WalkingPadKit

struct TodayView: View {
    @ObservedObject var live: LiveViewModel
    let store: SessionStore
    @AppStorage("dailyGoalSteps") private var goalSteps = 8000

    private var todaySteps: Int {
        store.totals(by: .day)
            .last(where: { Calendar.current.isDateInToday($0.bucketStart) })?.steps ?? 0
    }

    var body: some View {
        VStack(spacing: 16) {
            Gauge(
                value: Double(min(todaySteps, goalSteps)),
                in: 0...Double(goalSteps)
            ) {
                Text("Steps")
            } currentValueLabel: {
                Text("\(todaySteps)")
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .scaleEffect(2)
            .frame(height: 120)

            Text("\(todaySteps) / \(goalSteps) steps today").font(.headline)
            if let status = live.latest, status.isMoving {
                Text(String(format: "Now: %.1f km/h", status.speedKmh))
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
    }
}
