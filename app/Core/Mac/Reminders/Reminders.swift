import Foundation

public struct Reminders {
    private static let pane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders")!
    private static let refusal = "Openspot has no permission to use your reminders. Allow Openspot in Privacy & Security › Reminders, then try again."

    private let store: any ReminderStore
    private let clock: CalendarClock
    private let isInShow: Bool

    public init(store: any ReminderStore, now: Date = Date(), clock: Calendar = .current, locale: Locale = .current, isInShow: Bool) {
        self.store = store
        self.clock = CalendarClock(now: now, calendar: clock, locale: locale)
        self.isInShow = isInShow
    }

    public func due(days: Int, hiding hidden: [String]) async throws -> String {
        guard try await isAllowed() else { return CalendarAccess.unaskedText }
        let end = clock.end(ofDay: days)
        let reminders = await store.reminders(dueBefore: end, doneSince: clock.startOfToday, hiding: hidden)
            .filter { reminder in reminder.due.map { $0 < end } ?? false }
            .sorted { first, second in
                if first.due != second.due { return (first.due ?? end) < (second.due ?? end) }
                return first.title < second.title
            }
        return Self.text(reminders.map { $0.row(clock) })
    }

    public func lists() async throws -> String {
        guard try await isAllowed() else { return CalendarAccess.unaskedText }
        return Self.text(store.lists().map { $0.row() })
    }

    public func done(_ id: String, _ isDone: Bool) async throws -> String {
        _ = try await isAllowed()
        guard case .reminder(let reminder)? = CalendarItemID(id), try store.mark(reminder: reminder, done: isDone) else { throw CalendarItemID.missing(id) }
        return ""
    }

    public func move(_ id: String, to words: String, isDry: Bool, isAlerted: Bool = true) async throws -> String {
        guard let moment = TimeWords(words, locale: clock.locale).moment(now: clock.now, zone: clock.calendar.timeZone) else {
            throw SpotError.failed(1, "Openspot found no time in `\(words)`. Write one such as `in 1 hour` or `tomorrow 9:00`.")
        }
        _ = try await isAllowed()
        guard case .reminder(let key)? = CalendarItemID(id), let reminder = store.reminder(key) else { throw CalendarItemID.missing(id) }
        let due = moment.hasTime ? moment.date : clock.calendar.startOfDay(for: moment.date)
        let moved = Reminder(id: reminder.id, title: reminder.title, due: due, isAllDay: !moment.hasTime, list: reminder.list, doneAt: reminder.doneAt, url: reminder.url, notes: reminder.notes)
        if !isDry { guard try store.move(reminder: key, to: due, isAllDay: !moment.hasTime, isAlerted: isAlerted) else { throw CalendarItemID.missing(id) } }
        return Self.text([moved.row(clock)])
    }

    public func link(of id: String) async throws -> URL {
        _ = try await isAllowed()
        guard case .reminder(let key)? = CalendarItemID(id), let reminder = store.reminder(key),
              let link = URL(string: reminder.link) else { throw CalendarItemID.missing(id) }
        return link
    }

    public func add(_ words: String, isDry: Bool, fields: ReminderFields = ReminderFields()) async throws -> String {
        let (title, due, isAllDay) = try timing(of: words, at: fields.at)
        guard try await isAllowed() else { return CalendarAccess.unaskedText }
        let list = try fields.list.map { name in try listNamed(name, isDry: isDry) } ?? store.defaultList()
        guard let list else {
            throw SpotError.failed(1, "Openspot found no list for new reminders. Choose a default list in Reminders › Settings, then try again.")
        }
        let reminder = Reminder(id: "new", title: title, due: due, isAllDay: isAllDay, list: list, doneAt: nil, url: fields.url.flatMap(URL.init(string:)), notes: fields.notes)
        guard !isDry else { return Self.text([TextBlock(fields: [.init(key: "item", value: "reminder:new")] + reminder.row(clock).fields.dropFirst())]) }
        return Self.text([try store.add(reminder, isAlerted: fields.isAlerted).row(clock)])
    }

    public func open(in list: String) async throws -> String {
        guard try await isAllowed() else { return CalendarAccess.unaskedText }
        guard let found = store.lists().first(where: { $0.id == list }) ?? store.lists().first(where: { $0.title == list }) else { return "" }
        let reminders = await store.reminders(in: found.id)
            .filter { $0.doneAt == nil }
            .sorted { first, second in
                switch (first.due, second.due) {
                case let (one?, two?) where one != two: one < two
                case (.some, nil): true
                case (nil, .some): false
                default: first.title < second.title
                }
            }
        return Self.text(reminders.map { $0.row(clock) })
    }

    public func remove(_ id: String) async throws -> String {
        _ = try await isAllowed()
        guard case .reminder(let key)? = CalendarItemID(id), try store.remove(reminder: key) else { throw CalendarItemID.missing(id) }
        return ""
    }

    private func timing(of words: String, at: String?) throws -> (title: String, due: Date?, isAllDay: Bool) {
        guard let at else {
            let entry = try CalendarEntry(titled: words)
            let due = entry.date.map { entry.hasTime ? $0 : clock.calendar.startOfDay(for: $0) }
            return (entry.title, due, due != nil && !entry.hasTime)
        }
        let title = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw SpotError.failed(1, "Openspot needs a title, such as `Call mom`.") }
        if at == "none" { return (title, nil, false) }
        guard let moment = TimeWords(at, locale: clock.locale).moment(now: clock.now, zone: clock.calendar.timeZone) else {
            throw SpotError.failed(1, "Openspot found no time in `\(at)`. Write one such as `tomorrow 8:00` or `2026-11-11T08:00:00+01:00`, or `none` for no date.")
        }
        return (title, moment.hasTime ? moment.date : clock.calendar.startOfDay(for: moment.date), !moment.hasTime)
    }

    private func listNamed(_ name: String, isDry: Bool) throws -> CalendarList {
        if let list = store.lists().first(where: { $0.id == name }) ?? store.lists().first(where: { $0.title == name }) { return list }
        return isDry ? CalendarList(id: "new", title: name, account: "", color: nil) : try store.addList(titled: name)
    }

    private func isAllowed() async throws -> Bool {
        try await store.isAllowed(isInShow: isInShow, refusal: Self.refusal, pane: Self.pane)
    }

    private static func text(_ rows: [TextBlock]) -> String {
        rows.map { $0.text + "\n" }.joined()
    }
}
