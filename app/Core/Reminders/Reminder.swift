import Foundation

public struct Reminder: Equatable, Sendable {
    public let id: String
    public let title: String
    public let due: Date?
    public let isAllDay: Bool
    public let list: CalendarList
    public let doneAt: Date?
    public let url: URL?
    public let notes: String

    public init(id: String, title: String, due: Date?, isAllDay: Bool, list: CalendarList, doneAt: Date?, url: URL? = nil, notes: String = "") {
        self.id = id
        self.title = title
        self.due = due
        self.isAllDay = isAllDay
        self.list = list
        self.doneAt = doneAt
        self.url = url
        self.notes = notes
    }

    var link: String {
        CalendarItemID.reminderLink + id
    }

    func isLate(_ clock: CalendarClock) -> Bool {
        guard doneAt == nil, let due else { return false }
        return isAllDay ? due < clock.startOfToday : due < clock.now
    }

    func row(_ clock: CalendarClock) -> TextBlock {
        let isLate = isLate(clock)
        var fields: [TextBlock.Field] = [
            .init(key: "item", value: CalendarItemID.reminder(id).text),
            .init(key: "title", value: title),
            .init(key: "detail", value: "\(when(clock, isLate: isLate)) · \(list.title)"),
            .init(key: "icon", value: doneAt == nil ? "circle" : "checkmark.circle.fill"),
            .init(key: "tone", value: isLate ? "bad" : ""),
            .init(key: "due", value: due.map(clock.iso) ?? ""),
            .init(key: "allday", value: isAllDay ? "true" : ""),
            .init(key: "list", value: list.id),
            .init(key: "color", value: list.color ?? ""),
            .init(key: "done", value: doneAt == nil ? "false" : "true"),
            .init(key: "url", value: id == "new" ? "" : link),
            .init(key: "page", value: url?.absoluteString ?? ""),
            .init(key: "notes", value: notes)
        ]
        fields.removeAll { $0.value.isEmpty }
        return TextBlock(fields: fields)
    }

    private func when(_ clock: CalendarClock, isLate: Bool) -> String {
        guard doneAt == nil else { return "Done" }
        guard let due else { return "No date" }
        let time = isAllDay ? nil : clock.time(due)
        let day = clock.day(due) ?? (time == nil ? "Today" : nil)
        let words = [day, time].compactMap(\.self).joined(separator: " ")
        return isLate ? "Late · \(words)" : words
    }
}
