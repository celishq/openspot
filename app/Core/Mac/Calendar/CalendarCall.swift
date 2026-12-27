import Foundation

enum CalendarCall: NounCall {
    case events(days: Int, hidden: [String], isAll: Bool)
    case calendars
    case add(words: String, isDry: Bool)
    case show(id: String)

    private static let read = "read your calendar"

    static let noun = CommandNoun("calendar", guide: "calendar-and-reminders", verbs: [
        CommandVerb("events", "[--days <n>] [--all] [--hide <id>]...", rule: CallRule(use: .calendar, used: read, needs: [.calendars])) { words in
            words.fit.flatMap { fit in fit.rest.isEmpty ? fit.days.map { Self.events(days: $0, hidden: fit.values("--hide"), isAll: fit.has("--all")) } : nil }
        },
        CommandVerb("calendars", "", rule: CallRule(use: .calendar, used: read, needs: [.calendars])) { $0.none ? Self.calendars : nil },
        CommandVerb("add", "[--dry-run] <words>...", rule: CallRule(use: .calendar, used: "added an event", inShow: .changes("changes your calendars"), needs: [.calendars])) { words in
            words.fit.flatMap { $0.rest.isEmpty ? nil : Self.add(words: $0.rest.joined(separator: " "), isDry: $0.isDryRun) }
        },
        CommandVerb("show", "<id>", rule: CallRule(use: .calendar, used: "opened Calendar", inShow: .changes("opens Calendar"), mayNeed: [.automation])) { $0.one.map { Self.show(id: $0) } }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let (mac, store, isInShow) = (context.mac, context.events, context.isInShow)
        return CommandAnswer.work {
            let events = { try Events(store: store.open(), isInShow: isInShow) }
            switch self {
            case .events(let days, let hidden, let isAll): return try await events().events(days: days, hiding: hidden, isAll: isAll)
            case .calendars: return try await events().calendars()
            case .add(let words, let isDry): return try await events().add(words, isDry: isDry)
            case .show(let id):
                let day = try await events().day(of: id)
                do {
                    try await Mac.part(mac.calendar, "calendar").show(day)
                } catch {
                    throw Self.refusal(of: SpotError.reason(of: error))
                }
                return ""
            }
        }
    }

    private static let refusedAutomation = "(-1743)"

    private static func refusal(of said: String) -> SpotError {
        guard said.contains(refusedAutomation) else { return .failed(1, "Openspot cannot open Calendar. \(said)") }
        return .failed(1, "Openspot cannot open Calendar. Allow Openspot to control Calendar in \(MacAccess.automation.place), then try again.", fix: MacAccess.automation.pane)
    }
}
