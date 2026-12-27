import Foundation

enum RemindersCall: NounCall {
    case due(days: Int, hidden: [String])
    case lists
    case add(words: String, isDry: Bool, fields: ReminderFields = ReminderFields())
    case open(list: String)
    case remove(id: String)
    case done(id: String, isDone: Bool)
    case move(id: String, words: String, isDry: Bool, isAlerted: Bool = true)
    case show(id: String?)

    private static let read = "read your reminders"
    private static let change = "changes your reminders"

    static let noun = CommandNoun("reminders", guide: "calendar-and-reminders", verbs: [
        CommandVerb("due", "[--days <n>] [--hide <id>]...", rule: CallRule(use: .reminders, used: read, needs: [.reminders])) { words in
            words.fit.flatMap { fit in fit.rest.isEmpty ? fit.days.map { Self.due(days: $0, hidden: fit.values("--hide")) } : nil }
        },
        CommandVerb("lists", "", rule: CallRule(use: .reminders, used: read, needs: [.reminders])) { $0.none ? Self.lists : nil },
        CommandVerb("add", "[--dry-run] [--url <link>] [--notes <text>] [--at <time>] [--list <list>] [--no-alert] <words>...", rule: CallRule(use: .reminders, used: "added a reminder", inShow: .changes(change), needs: [.reminders])) { words in
            words.fit.flatMap { fit in
                fit.rest.isEmpty ? nil : Self.add(words: fit.rest.joined(separator: " "), isDry: fit.isDryRun, fields: ReminderFields(
                    url: fit.value("--url"), notes: fit.value("--notes") ?? "", at: fit.value("--at"), list: fit.value("--list"), isAlerted: !fit.has("--no-alert")))
            }
        },
        CommandVerb("in", "<list>", rule: CallRule(use: .reminders, used: read, needs: [.reminders])) { $0.one.map { Self.open(list: $0) } },
        CommandVerb("remove", "<id>", rule: CallRule(use: .reminders, used: "removed a reminder", inShow: .changes(change), needs: [.reminders])) { $0.one.map { Self.remove(id: $0) } },
        CommandVerb("done", "<id> [true|false]", rule: CallRule(use: .reminders, used: "changed a reminder", inShow: .changes(change), needs: [.reminders])) { words in
            switch words.rest.count {
            case 1: Self.done(id: words.rest[0], isDone: true)
            case 2 where ["true", "false"].contains(words.rest[1]): Self.done(id: words.rest[0], isDone: words.rest[1] == "true")
            default: nil
            }
        },
        CommandVerb("move", "<id> [--dry-run] [--no-alert] <words>...", rule: CallRule(use: .reminders, used: "moved a reminder", inShow: .changes(change), needs: [.reminders])) { words in
            words.fit.flatMap { fit in fit.rest.count < 2 ? nil : Self.move(id: fit.rest[0], words: fit.rest.dropFirst().joined(separator: " "), isDry: fit.isDryRun, isAlerted: !fit.has("--no-alert")) }
        },
        CommandVerb("show", "[<id>]", rule: CallRule(use: .reminders, used: "opened Reminders", inShow: .changes("opens Reminders"))) { $0.none ? Self.show(id: nil) : $0.one.map { Self.show(id: $0) } }
    ])

    private static let app = URL(string: "x-apple-reminderkit://")!

    func work(in context: CallContext) -> CommandAPI.Work? {
        let (mac, store, isInShow) = (context.mac, context.reminders, context.isInShow)
        return CommandAnswer.work {
            let reminders = { try Reminders(store: store.open(), isInShow: isInShow) }
            switch self {
            case .due(let days, let hidden): return try await reminders().due(days: days, hiding: hidden)
            case .lists: return try await reminders().lists()
            case .add(let words, let isDry, let fields): return try await reminders().add(words, isDry: isDry, fields: fields)
            case .open(let list): return try await reminders().open(in: list)
            case .remove(let id): return try await reminders().remove(id)
            case .done(let id, let isDone): return try await reminders().done(id, isDone)
            case .move(let id, let words, let isDry, let isAlerted): return try await reminders().move(id, to: words, isDry: isDry, isAlerted: isAlerted)
            case .show(let id):
                var link = Self.app
                if let id { link = try await reminders().link(of: id) }
                guard try await Mac.part(mac.reminders, "reminders").open(link) else { throw SpotError.failed(1, "Openspot cannot open Reminders, so it cannot show \(id ?? "your lists").") }
                return ""
            }
        }
    }
}
