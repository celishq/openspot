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
        CommandVerb("due", "[--days n] [--hide id]...", rule: CallRule(use: .reminders, used: read, needs: [.reminders])) { words in
            words.fit.flatMap { fit in fit.rest.isEmpty ? fit.days.map { Self.due(days: $0, hidden: fit.values("--hide")) } : nil }
        },
        CommandVerb("lists", "", rule: CallRule(use: .reminders, used: read, needs: [.reminders])) { $0.none ? Self.lists : nil },
        CommandVerb("add", "[--dry-run] [--url link] [--notes text] [--at time] [--list list] [--no-alert] <words>...", rule: CallRule(use: .reminders, used: "added a reminder", inShow: .changes(change), needs: [.reminders])) { words in
            words.fit.flatMap { fit in
                fit.rest.isEmpty ? nil : Self.add(words: fit.rest.joined(separator: " "), isDry: fit.has("--dry-run"), fields: ReminderFields(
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
            words.fit.flatMap { fit in fit.rest.count < 2 ? nil : Self.move(id: fit.rest[0], words: fit.rest.dropFirst().joined(separator: " "), isDry: fit.has("--dry-run"), isAlerted: !fit.has("--no-alert")) }
        },
        CommandVerb("show", "[<id>]", rule: CallRule(use: .reminders, used: "opened Reminders", inShow: .changes("opens Reminders"))) { $0.none ? Self.show(id: nil) : $0.one.map { Self.show(id: $0) } }
    ])

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        switch self {
        case .add(_, true, _), .move(_, _, true, _): break
        default: return rule
        }
        var rule = rule
        rule.inShow = .free
        return rule
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let reminders = context.reminders
        return switch self {
        case .due(let days, let hidden): reminders.due(days: days, hiding: hidden, isInShow: context.isInShow)
        case .lists: reminders.lists(isInShow: context.isInShow)
        case .add(let words, let isDry, let fields): reminders.add(words, isDry: isDry, fields: fields, isInShow: context.isInShow)
        case .open(let list): reminders.open(in: list, isInShow: context.isInShow)
        case .remove(let id): reminders.remove(id, isInShow: context.isInShow)
        case .done(let id, let isDone): reminders.done(id, isDone, isInShow: context.isInShow)
        case .move(let id, let words, let isDry, let isAlerted): reminders.move(id, to: words, isDry: isDry, isAlerted: isAlerted, isInShow: context.isInShow)
        case .show(let id): reminders.show(id, isInShow: context.isInShow)
        }
    }
}
