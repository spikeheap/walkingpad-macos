import AppKit
import Foundation
import WalkingPadKit

enum ExportService {
    static func csv(_ sessions: [WalkingSession]) -> String {
        var rows = ["start,end,durationSec,steps,distanceKm,avgSpeedKmh,maxSpeedKmh,source"]
        let formatter = ISO8601DateFormatter()
        for session in sessions {
            let cols = [
                formatter.string(from: session.start), formatter.string(from: session.end),
                "\(session.durationSec)", "\(session.steps)", "\(session.distanceKm)",
                "\(session.avgSpeedKmh)", "\(session.maxSpeedKmh)", session.source.rawValue,
            ]
            rows.append(cols.joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }

    static func json(_ sessions: [WalkingSession]) -> Data {
        struct Row: Codable {
            let start: Date
            let end: Date
            let durationSec: Int
            let steps: Int
            let distanceKm: Double
            let avgSpeedKmh: Double
            let maxSpeedKmh: Double
            let source: String
        }
        let rows = sessions.map {
            Row(
                start: $0.start, end: $0.end, durationSec: $0.durationSec, steps: $0.steps,
                distanceKm: $0.distanceKm, avgSpeedKmh: $0.avgSpeedKmh,
                maxSpeedKmh: $0.maxSpeedKmh, source: $0.source.rawValue)
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .prettyPrinted
        return (try? encoder.encode(rows)) ?? Data()
    }

    @MainActor
    static func save(text: String, suggestedName: String) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = suggestedName
        if panel.runModal() == .OK, let url = panel.url {
            try? text.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
