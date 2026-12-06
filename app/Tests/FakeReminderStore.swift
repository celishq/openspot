import Foundation
@testable import OpenspotCore

final class FakeReminderStore: ReminderStore, @unchecked Sendable {
    struct Range: Equatable {
        let start: Date
        let end: Date
        let hidden: [String]
    }

    struct Mark: Equatable {
        let id: String
        let isDone: Bool
    }

    struct Move: Equatable {
        let id: String
        let due: Date
        let isAllDay: Bool
        var isAlerted = true
    }

    private(set) var allReminders: [Reminder]
    private let list: CalendarList?
    private var state: CalendarAccess
    private let answer: CalendarAccess
    private(set) var asks = 0
    private(set) var ranges: [Range] = []
    private(set) var marks: [Mark] = []
    private(set) var added: [Reminder] = []
    private(set) var moves: [Move] = []
    private(set) var alerts: [Bool] = []
    private(set) var madeLists: [String] = []
    private(set) var removed: [String] = []
    private var shownLists: [CalendarList]

    init(reminders: [Reminder] = [], lists: [CalendarList] = [], defaultList: CalendarList? = nil, access: CalendarAccess = .allowed, answer: CalendarAccess = .allowed) {
        allReminders = reminders
        shownLists = lists
        list = defaultList
        state = access
        self.answer = answer
    }

    func access() -> CalendarAccess {
        state
    }

    func ask() async -> CalendarAccess {
        asks += 1
        state = answer
        return answer
    }

    func reminders(dueBefore end: Date, doneSince start: Date, hiding hidden: [String]) async -> [Reminder] {
        ranges.append(Range(start: start, end: end, hidden: hidden))
        return allReminders.filter { reminder in
            guard let done = reminder.doneAt else { return reminder.due.map { $0 < end } ?? false }
            return done >= start
        }
    }

    func reminder(_ id: String) -> Reminder? {
        allReminders.first { $0.id == id }
    }

    func mark(reminder id: String, done: Bool) throws -> Bool {
        guard let index = allReminders.firstIndex(where: { $0.id == id }) else { return false }
        marks.append(Mark(id: id, isDone: done))
        let old = allReminders[index]
        allReminders[index] = Reminder(id: id, title: old.title, due: old.due, isAllDay: old.isAllDay, list: old.list, doneAt: done ? Date() : nil, url: old.url, notes: old.notes)
        return true
    }

    func move(reminder id: String, to due: Date, isAllDay: Bool, isAlerted: Bool) throws -> Bool {
        guard let index = allReminders.firstIndex(where: { $0.id == id }) else { return false }
        moves.append(Move(id: id, due: due, isAllDay: isAllDay, isAlerted: isAlerted))
        let old = allReminders[index]
        allReminders[index] = Reminder(id: id, title: old.title, due: due, isAllDay: isAllDay, list: old.list, doneAt: old.doneAt, url: old.url, notes: old.notes)
        return true
    }

    func lists() -> [CalendarList] {
        shownLists
    }

    func defaultList() -> CalendarList? {
        list
    }

    func add(_ reminder: Reminder, isAlerted: Bool) throws -> Reminder {
        added.append(reminder)
        alerts.append(isAlerted)
        let saved = Reminder(id: "saved-\(added.count)", title: reminder.title, due: reminder.due, isAllDay: reminder.isAllDay, list: reminder.list, doneAt: nil, url: reminder.url, notes: reminder.notes)
        allReminders.append(saved)
        return saved
    }

    func addList(titled title: String) throws -> CalendarList {
        madeLists.append(title)
        let made = CalendarList(id: "made-\(madeLists.count)", title: title, account: "iCloud", color: nil)
        shownLists.append(made)
        return made
    }

    func reminders(in list: String) async -> [Reminder] {
        allReminders.filter { $0.list.id == list }
    }

    func remove(reminder id: String) throws -> Bool {
        guard allReminders.contains(where: { $0.id == id }) else { return false }
        removed.append(id)
        allReminders.removeAll { $0.id == id }
        return true
    }
}
