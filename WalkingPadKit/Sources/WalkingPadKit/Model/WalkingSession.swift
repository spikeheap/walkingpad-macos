public import Foundation
public import SwiftData

@Model
public final class WalkingSession {
    public var start: Date
    public var end: Date
    public var durationSec: Int
    public var steps: Int
    public var distanceKm: Double
    public var avgSpeedKmh: Double
    public var maxSpeedKmh: Double
    public var sourceRaw: String

    public var source: SessionSource {
        get { SessionSource(rawValue: sourceRaw) ?? .live }
        set { sourceRaw = newValue.rawValue }
    }

    public init(start: Date, end: Date, durationSec: Int, steps: Int,
                distanceKm: Double, avgSpeedKmh: Double, maxSpeedKmh: Double,
                source: SessionSource) {
        self.start = start
        self.end = end
        self.durationSec = durationSec
        self.steps = steps
        self.distanceKm = distanceKm
        self.avgSpeedKmh = avgSpeedKmh
        self.maxSpeedKmh = maxSpeedKmh
        self.sourceRaw = source.rawValue
    }
}
