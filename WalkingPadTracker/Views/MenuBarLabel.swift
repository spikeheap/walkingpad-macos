import SwiftUI
import WalkingPadKit

/// The view shown in the macOS menu bar. Optionally a goal-progress ring and/or a
/// fixed-width step count, each toggled in Settings. The whole label opens the menu
/// when clicked (MenuBarExtra default), so any part is a valid click target.
struct MenuBarLabel: View {
    @ObservedObject var live: LiveViewModel
    let store: SessionStore
    @AppStorage("menuBarShowRing") private var showRing = true
    @AppStorage("menuBarShowSteps") private var showSteps = false
    @AppStorage("dailyGoalSteps") private var goalSteps = 8000

    private var pendingTodaySteps: Int {
        guard let pending = live.pending, Calendar.current.isDateInToday(pending.start) else {
            return 0
        }
        return pending.steps
    }
    private var todaySteps: Int {
        let saved =
            store.totals(by: .day)
            .last(where: { Calendar.current.isDateInToday($0.bucketStart) })?.steps ?? 0
        return saved + pendingTodaySteps
    }
    private var progress: Double { min(1, Double(todaySteps) / Double(max(goalSteps, 1))) }

    var body: some View {
        HStack(spacing: 5) {
            if showRing { ring }
            if showSteps { steps }
            if !showRing && !showSteps { Image(systemName: "figure.walk") }
        }
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(.tertiary, lineWidth: 2)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(.primary, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 15, height: 15)
    }

    // Fixed width + monospaced digits so a growing count never reflows the menu bar.
    private var steps: some View {
        Text("\(todaySteps)")
            .font(.system(size: 11, weight: .medium))
            .monospacedDigit()
            .frame(width: 44, alignment: .trailing)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.tertiary, lineWidth: 0.5))
    }
}
