import Foundation

enum AliasCall: NounCall {
    case list(PrintForm)
    case add(String, spot: String, run: String?)
    case remove(String)

    static let change = CallRule(use: .app, used: "changed an alias", inShow: .changes("changes an alias"))

    static let noun = CommandNoun("alias", verbs: [
        CommandVerb("list", "[--json]", rule: CallRule(use: .app, used: "read your aliases")) { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.list($0.form) : nil }
        },
        CommandVerb("add", "<word> <id> [run]", rule: change) { words in
            (2...3).contains(words.rest.count) ? Self.add(words.rest[0], spot: words.rest[1], run: words.rest.dropFirst(2).first) : nil
        },
        CommandVerb("remove", "<word>", rule: change) { $0.one.map(Self.remove) }
    ])

    private struct Listed: PrintedRecord {
        let item: String
        let title: String
        let spot: String
        let run: String?
        let name: String
        let icon: String?
        let found: Bool

        init(_ standing: AliasStanding) {
            item = standing.alias.word
            title = standing.alias.row.title
            spot = standing.alias.row.spot
            run = standing.alias.row.run
            name = standing.name
            icon = standing.icon
            found = standing.isFound
        }

        var blocks: [[(String, String?)]] {
            [[("item", item), ("title", title), ("spot", spot), ("run", run), ("name", name), ("icon", icon), ("found", String(found))]]
        }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .list(let form):
            guard let app = context.app else { return CommandAnswer.notRunning("alias list") }
            return CommandAnswer.work { try form.text(of: await app.aliases().map(Listed.init)) }
        case .add(let word, let spot, let run):
            guard let app = context.app else { return CommandAnswer.notRunning("alias add") }
            return CommandAnswer.work {
                let change = try await app.add(alias: word, to: spot, run: run)
                let moved = change.moved.map { "It opened \($0.row.title) before.\n" } ?? ""
                let replaced = change.replaced.map { "It takes the place of \($0.word).\n" } ?? ""
                return "\(change.alias.word) opens \(change.alias.row.title).\n" + moved + replaced
            }
        case .remove(let word):
            guard let app = context.app else { return CommandAnswer.notRunning("alias remove") }
            return CommandAnswer.work {
                let alias = try await app.remove(alias: word)
                return "\(alias.word) no longer opens \(alias.row.title).\n"
            }
        }
    }
}
