import AppKit
import SwiftUI
import WalkingPadKit

/// The view shown in the macOS menu bar. Optionally a goal-progress ring and/or a
/// fixed-width step count, each toggled in Settings. The whole label opens the menu
/// when clicked (MenuBarExtra default), so any part is a valid click target.
///
/// MenuBarExtra reliably renders an `Image` label but arbitrary SwiftUI views can
/// silently fail to appear, so the custom content is rasterised into a template
/// image. The rasterisation runs in a change-driven `.task` — NOT in `body` —
/// because calling `ImageRenderer` during the render pass can deadlock the main
/// thread against the render server.
struct MenuBarLabel: View {
    @ObservedObject var live: LiveViewModel
    let store: SessionStore
    @ObservedObject var coordinator: AppCoordinator
    @AppStorage("menuBarShowRing") private var showRing = true
    @AppStorage("menuBarShowSteps") private var showSteps = false
    @AppStorage("dailyGoalSteps") private var goalSteps = 8000
    @Environment(\.openWindow) private var openWindow

    @State private var image = MenuBarLabel.fallbackImage

    var body: some View {
        Image(nsImage: image)
            .task(id: renderKey) { image = renderedImage() }
            .onChange(of: coordinator.openDashboardSignal) { _, _ in
                openWindow(id: "main")
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
    }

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

    /// Re-rasterise only when something visible changes — the ring to ~1% of goal,
    /// the count to the step — rather than on every status poll.
    private var renderKey: String {
        let stepsKey = showSteps ? todaySteps : 0
        let progressKey = showRing ? Int(progress * 100) : 0
        return "\(showRing)-\(showSteps)-\(stepsKey)-\(progressKey)"
    }

    private func renderedImage() -> NSImage {
        let renderer = ImageRenderer(content: content)
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        renderer.scale = scale
        guard let cgImage = renderer.cgImage else { return Self.fallbackImage }
        let size = NSSize(
            width: CGFloat(cgImage.width) / scale, height: CGFloat(cgImage.height) / scale)
        let image = NSImage(cgImage: cgImage, size: size)
        image.isTemplate = true  // let the menu bar tint it for light/dark
        return image
    }

    private static let fallbackImage: NSImage =
        NSImage(systemSymbolName: "figure.walk", accessibilityDescription: "WalkingPad")
        ?? NSImage()

    // Black with varying opacity so the template tint preserves the faint track vs
    // the solid progress arc.
    private var content: some View {
        HStack(spacing: 5) {
            if showRing { ring }
            if showSteps { stepsBadge }
            if !showRing && !showSteps { Image(systemName: "figure.walk") }
        }
        .frame(height: 18)
        .padding(.horizontal, 1)
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(.black.opacity(0.3), lineWidth: 2)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(.black, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 14, height: 14)
    }

    private var stepsBadge: some View {
        Text("\(todaySteps)")
            .font(.system(size: 11, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(.black)
            .frame(width: 42, alignment: .trailing)
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(.black.opacity(0.5), lineWidth: 0.5))
    }
}
