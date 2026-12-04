import EventKit
import OpenspotCore

final class SpotReminderStore: ReminderStore, @unchecked Sendable {
    private let store = EKEventStore()

    func access() -> CalendarAccess {
        CalendarAccess(of: .reminder)
    }

    func ask() async -> CalendarAccess {
        (try? await store.requestFullAccessToReminders()) == true ? .allowed : .denied
    }

    func reminders(dueBefore end: Date, doneSince start: Date, hiding hidden: [String]) async -> [Reminder] {
        let shown = store.calendars(for: .reminder).filter { !hidden.contains($0.calendarIdentifier) }
        guard !shown.isEmpty else { return [] }
        let open = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: end, calendars: shown)
        let done = store.predicateForCompletedReminders(withCompletionDateStarting: start, ending: nil, calendars: shown)
        return await fetch(open) + fetch(done)
    }

    func reminder(_ id: String) -> Reminder? {
        (store.calendarItem(withIdentifier: id) as? EKReminder).map(Self.reminder)
    }

    func mark(reminder id: String, done: Bool) throws -> Bool {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else { return false }
        reminder.isCompleted = done
        try store.save(reminder, commit: true)
        return true
    }

    func move(reminder id: String, to due: Date, isAllDay: Bool) throws -> Bool {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else { return false }
        let parts: Set<Calendar.Component> = isAllDay ? [.year, .month, .day] : [.year, .month, .day, .hour, .minute]
        reminder.dueDateComponents = Calendar.current.dateComponents(parts, from: due)
        for alarm in reminder.alarms ?? [] where alarm.absoluteDate != nil { reminder.removeAlarm(alarm) }
        if !isAllDay { reminder.addAlarm(EKAlarm(absoluteDate: due)) }
        try store.save(reminder, commit: true)
        return true
    }

    func lists() -> [CalendarList] {
        store.calendars(for: .reminder).map(SpotEventStore.list)
    }

    func defaultList() -> CalendarList? {
        store.defaultCalendarForNewReminders().map(SpotEventStore.list)
    }

    func add(_ reminder: Reminder) throws -> Reminder {
        let new = EKReminder(eventStore: store)
        new.title = reminder.title
        new.calendar = store.defaultCalendarForNewReminders()
        if let due = reminder.due {
            let parts: Set<Calendar.Component> = reminder.isAllDay ? [.year, .month, .day] : [.year, .month, .day, .hour, .minute]
            new.dueDateComponents = Calendar.current.dateComponents(parts, from: due)
            if !reminder.isAllDay { new.addAlarm(EKAlarm(absoluteDate: due)) }
        }
        try store.save(new, commit: true)
        return Reminder(id: new.calendarItemIdentifier, title: reminder.title, due: reminder.due, isAllDay: reminder.isAllDay, list: SpotEventStore.list(new.calendar), doneAt: nil)
    }

    func sample(_ reach: DateInterval) async -> CalendarSample? {
        guard access() == .allowed else { return nil }
        let open = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: reach.end, calendars: nil)
        let done = store.predicateForCompletedReminders(withCompletionDateStarting: reach.start, ending: nil, calendars: nil)
        return await CalendarSample(edits: edits(open) + edits(done))
    }

    private func edits(_ predicate: NSPredicate) async -> [Date?] {
        await withCheckedContinuation { answer in
            store.fetchReminders(matching: predicate) { reminders in
                answer.resume(returning: (reminders ?? []).map(\.lastModifiedDate))
            }
        }
    }

    private func fetch(_ predicate: NSPredicate) async -> [Reminder] {
        await withCheckedContinuation { answer in
            store.fetchReminders(matching: predicate) { reminders in
                answer.resume(returning: (reminders ?? []).map(Self.reminder))
            }
        }
    }

    private static func reminder(_ reminder: EKReminder) -> Reminder {
        let parts = reminder.dueDateComponents
        return Reminder(
            id: reminder.calendarItemIdentifier,
            title: reminder.title ?? "",
            due: parts.flatMap { Calendar.current.date(from: $0) },
            isAllDay: parts != nil && parts?.hour == nil,
            list: SpotEventStore.list(reminder.calendar),
            doneAt: reminder.isCompleted ? reminder.completionDate ?? Date() : nil
        )
    }
}
