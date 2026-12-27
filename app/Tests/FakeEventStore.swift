import Foundation
@testable import OpenspotCore

final class FakeEventStore: EventStore {
    private let allEvents: [Event]
    private let allCalendars: [CalendarList]
    private let calendar: CalendarList?
    private var state: AccessStatus
    private let answer: AccessStatus
    private(set) var asks = 0
    private(set) var ranges: [AskedRange] = []
    private(set) var added: [Event] = []

    init(events: [Event] = [], calendars: [CalendarList] = [], defaultCalendar: CalendarList? = nil, access: AccessStatus = .allowed, answer: AccessStatus = .allowed) {
        allEvents = events
        allCalendars = calendars
        calendar = defaultCalendar
        state = access
        self.answer = answer
    }

    func access() -> AccessStatus {
        state
    }

    func ask() async -> AccessStatus {
        asks += 1
        state = answer
        return answer
    }

    func events(from start: Date, to end: Date, hiding hidden: [String]) -> [Event] {
        ranges.append(AskedRange(start: start, end: end, hidden: hidden))
        return allEvents.filter { $0.start < end && $0.end > start }
    }

    func calendars() -> [CalendarList] {
        allCalendars
    }

    func defaultCalendar() -> CalendarList? {
        calendar
    }

    func add(_ event: Event) throws -> Event {
        added.append(event)
        return Event(id: "saved-\(added.count)", title: event.title, start: event.start, end: event.end, isAllDay: event.isAllDay, calendar: calendar!, location: nil, url: nil, notes: nil)
    }
}
