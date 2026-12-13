import Foundation

public protocol ReminderStore: CalendarStore {
    func reminders(dueBefore end: Date, doneSince start: Date, hiding hidden: [String]) async -> [Reminder]
    func reminder(_ id: String) -> Reminder?
    func mark(reminder id: String, done: Bool) throws -> Bool
    func move(reminder id: String, to due: Date, isAllDay: Bool, isAlerted: Bool) throws -> Bool
    func lists() -> [CalendarList]
    func defaultList() -> CalendarList?
    func add(_ reminder: Reminder, isAlerted: Bool) throws -> Reminder
    func addList(titled title: String) throws -> CalendarList
    func reminders(in list: String) async -> [Reminder]
    func remove(reminder id: String) throws -> Bool
}
