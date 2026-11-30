import Foundation

public struct CalendarReach: Equatable, Sendable {
    public let days: Int

    public init(days: Int) {
        self.days = days
    }

    public func interval(at now: Date, in calendar: Calendar) -> DateInterval {
        let clock = CalendarClock(now: now, calendar: calendar, locale: .current)
        let start = clock.end(ofDay: -1)
        return DateInterval(start: start, end: max(start, clock.end(ofDay: days)))
    }
}
