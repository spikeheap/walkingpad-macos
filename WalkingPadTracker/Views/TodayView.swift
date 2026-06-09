import SwiftUI
import WalkingPadKit

struct TodayView: View {
    @ObservedObject var live: LiveViewModel
    let store: SessionStore
    @AppStorage("dailyGoalSteps") private var goalSteps = 8000

    private var today: PeriodTotals? {
        store.totals(by: .day)
            .last(where: { Calendar.current.isDateInToday($0.bucketStart) })
    }
    // The in-progress session isn't saved yet, so add it on top of today's totals.
    private var pendingToday: ActiveTotals? {
        guard let pending = live.pending, Calendar.current.isDateInToday(pending.start) else {
            return nil
        }
        return pending
    }
    private var steps: Int { (today?.steps ?? 0) + (pendingToday?.steps ?? 0) }
    private var distanceKm: Double { (today?.distanceKm ?? 0) + (pendingToday?.distanceKm ?? 0) }
    private var durationSec: Int { (today?.durationSec ?? 0) + (pendingToday?.durationSec ?? 0) }
    private var progress: Double { Double(steps) / Double(max(goalSteps, 1)) }

    var body: some View {
        VStack(spacing: 24) {
            ring
            HStack(spacing: 40) {
                metric(
                    "Distance", distanceKm.formatted(.number.precision(.fractionLength(2))),
                    unit: "km")
                metric("Time", timeString(durationSec), unit: "")
            }
            if let status = live.latest, status.isMoving {
                Label(
                    "\(status.speedKmh.formatted(.number.precision(.fractionLength(1)))) km/h now",
                    systemImage: "figure.walk"
                )
                .foregroundStyle(.secondary)
            }
        }
        .padding(24)
    }

    // A vector ring — crisp at any size, unlike a scaled-up accessory gauge.
    private var ring: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 16)
            Circle()
                .trim(from: 0, to: min(1, progress))
                .stroke(.green, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Text("\(steps)")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("of \(goalSteps)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 200, height: 200)
    }

    private func metric(_ label: String, _ value: String, unit: String) -> some View {
        VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.title.bold()).monospacedDigit()
                if !unit.isEmpty {
                    Text(unit).font(.callout).foregroundStyle(.secondary)
                }
            }
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func timeString(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
    }
}
