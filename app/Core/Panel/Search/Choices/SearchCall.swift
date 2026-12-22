import Foundation

enum SearchCall: NounCall {
    case list(PrintForm)
    case hidden(PrintForm)
    case change(SearchChange)

    static let noun = CommandNoun("search", verbs: [
        CommandVerb("list", "[--json]") { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.list($0.form) : nil }
        },
        CommandVerb("order", "<id>...", rule: CallRule(inShow: .changes("changes the search"))) { words in
            words.none ? nil : Self.change(.order(words.rest))
        },
        CommandVerb("on", "<id>", rule: CallRule(inShow: .changes("changes the search"))) { $0.one.map { Self.change(.turn($0, isOn: true)) } },
        CommandVerb("off", "<id>", rule: CallRule(inShow: .changes("changes the search"))) { $0.one.map { Self.change(.turn($0, isOn: false)) } },
        CommandVerb("hidden", "[--json]") { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.hidden($0.form) : nil }
        },
        CommandVerb("hide", "<id> <run>", rule: CallRule(inShow: .changes("changes the search"))) { words in
            words.rest.count == 2 ? Self.change(.hide(SearchRow(source: words.rest[0], item: words.rest[1], title: words.rest[1]))) : nil
        },
        CommandVerb("unhide", "<id> <run>", rule: CallRule(inShow: .changes("changes the search"))) { words in
            words.rest.count == 2 ? Self.change(.unhide(SearchRow(source: words.rest[0], item: words.rest[1], title: words.rest[1]))) : nil
        },
    ])

    private struct Listed: PrintedRecord {
        let id: String
        let name: String
        let search: Bool

        init(_ source: SearchSource) {
            id = source.id
            name = source.name
            search = source.isOn
        }

        var blocks: [[(String, String?)]] {
            [[("item", id), ("title", name), ("detail", search ? "In the search" : "Out of the search"), ("search", String(search))]]
        }
    }

    private struct Hidden: PrintedRecord {
        let run: String
        let title: String
        let spot: String

        init(_ row: SearchRow) {
            run = row.item
            title = row.title
            spot = row.source
        }

        var blocks: [[(String, String?)]] {
            [[("item", run), ("title", title), ("spot", spot)]]
        }
    }

    private static func verb(of change: SearchChange) -> String {
        switch change {
        case .order: "order"
        case .turn(_, _, let isOn): isOn ? "on" : "off"
        case .hide: "hide"
        case .unhide: "unhide"
        }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .list(let form):
            guard let app = context.app else { return CommandAnswer.notRunning("search list") }
            return CommandAnswer.work {
                try form.text(of: await app.searchSources().map(Listed.init))
            }
        case .hidden(let form):
            guard let app = context.app else { return CommandAnswer.notRunning("search hidden") }
            return CommandAnswer.work {
                try form.text(of: await app.searchSources().flatMap(\.hidden).map(Hidden.init))
            }
        case .change(let change):
            guard let app = context.app else { return CommandAnswer.notRunning("search \(Self.verb(of: change))") }
            return CommandAnswer.work {
                let before = await app.searchSources()
                let named = { (id: String) throws -> SearchSource in
                    guard let source = before.first(where: { $0.id == id }) else {
                        throw SpotError.failed(1, "No spot `\(id)` joins the search. Run `openspot search list` to see each one.")
                    }
                    return source
                }
                switch change {
                case .order(let ids):
                    _ = try ids.map(named)
                    let sources = try await app.changeSearch(change)
                    return "The search shows \(sources.map(\.name).joined(separator: ", ")) in this order.\n"
                case .turn(let id, _, let isOn):
                    let found = try before.contains { $0.id == id } ? nil : context.places.spots.scan().scripts.first { $0.id == id && $0.offers(.search) }
                    let name = try found?.name ?? named(id).name
                    _ = try await app.changeSearch(change)
                    return "\(name) is \(isOn ? "in" : "out of") the search.\n"
                case .hide(let row):
                    let source = try named(row.source)
                    let sources = try await app.changeSearch(change)
                    let title = sources.first { $0.id == source.id }?.hidden.first { $0.id == row.id }?.title ?? row.title
                    return "\(title) of \(source.name) is out of the search.\n"
                case .unhide(let row):
                    let source = try named(row.source)
                    guard let hidden = source.hidden.first(where: { $0.id == row.id }) else {
                        throw SpotError.failed(1, "No item `\(row.item)` of `\(row.source)` is hidden from the search. Run `openspot search hidden` to see each one.")
                    }
                    _ = try await app.changeSearch(change)
                    return "\(hidden.title) of \(source.name) is in the search again.\n"
                }
            }
        }
    }
}
