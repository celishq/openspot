import Foundation

enum CalendarCall: NounCall {
    case events(days: Int, hidden: [String], isAll: Bool)
    case calendars
    case add(words: String, isDry: Bool)
    case show(id: String)

    private static let read = "read your calendar"

    static let noun = CommandNoun("calendar", guide: "calendar-and-reminders", verbs: [
        CommandVerb("events", "[--days n] [--all] [--hide id]...", rule: CallRule(use: .calendar, used: read, needs: [.calendars])) { words in
            words.fit.flatMap { fit in fit.rest.isEmpty ? fit.days.map { Self.events(days: $0, hidden: fit.values("--hide"), isAll: fit.has("--all")) } : nil }
        },
        CommandVerb("calendars", "", rule: CallRule(use: .calendar, used: read, needs: [.calendars])) { $0.none ? Self.calendars : nil },
        CommandVerb("add", "[--dry-run] <words>...", rule: CallRule(use: .calendar, used: "added an event", inShow: .changes("changes your calendars"), needs: [.calendars])) { words in
            words.fit.flatMap { $0.rest.isEmpty ? nil : Self.add(words: $0.rest.joined(separator: " "), isDry: $0.has("--dry-run")) }
        },
        CommandVerb("show", "<id>", rule: CallRule(use: .calendar, used: "opened Calendar", inShow: .changes("opens Calendar"), mayNeed: [.automation])) { $0.one.map { Self.show(id: $0) } }
    ])

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        guard case .add(_, true) = self else { return rule }
        var rule = rule
        rule.inShow = .free
        return rule
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let calendar = context.calendar
        return switch self {
        case .events(let days, let hidden, let isAll): calendar.events(days: days, hiding: hidden, isAll: isAll, isInShow: context.isInShow)
        case .calendars: calendar.calendars(isInShow: context.isInShow)
        case .add(let words, let isDry): calendar.add(words, isDry: isDry, isInShow: context.isInShow)
        case .show(let id): calendar.show(id, isInShow: context.isInShow)
        }
    }
}
