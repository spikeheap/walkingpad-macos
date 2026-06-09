public import Foundation

public enum Period: String, CaseIterable, Sendable {
    case day, week, month

    /// The canonical start-instant of the bucket containing `date`.
    public func bucket(for date: Date, calendar: Calendar) -> Date {
        switch self {
        case .day:
            return calendar.startOfDay(for: date)
        case .week:
            return calendar.dateInterval(of: .weekOfYear, for: date)!.start
        case .month:
            return calendar.dateInterval(of: .month, for: date)!.start
        }
    }
}
