import Foundation

enum SearchCall: NounCall {
    case list(PrintForm)
    case hidden(PrintForm)
    case change(SearchChange)

    static let noun = CommandNoun("search", group: .app, verbs: [
        CommandVerb("list", "[--json]", "Prints an item, an item=<id> block, for each spot whose rows join the panel's search, in the search's order, each with search=true or search=false.") { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.list($0.form) : nil }
        },
        CommandVerb("order", "<id>...", "Puts the rows of these spots first in the panel's search, in this order. Each spot it leaves out follows them.", rule: CallRule(inShow: .changes("changes the search"))) { words in
            words.none ? nil : Self.change(.order(words.rest))
        },
        CommandVerb("on", "<id>", "Puts a spot and its rows back in the panel's search.", rule: CallRule(inShow: .changes("changes the search"))) { $0.one.map { Self.change(.turn($0, isOn: true)) } },
        CommandVerb("off", "<id>", "Keeps a spot and its rows out of the panel's search.", rule: CallRule(inShow: .changes("changes the search"))) { $0.one.map { Self.change(.turn($0, isOn: false)) } },
        CommandVerb("hidden", "[--json]", "Prints an item, an item=<run> block with its spot and title, for each row hidden from the panel's search.") { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.hidden($0.form) : nil }
        },
        CommandVerb("hide", "<id> <run>", "Keeps one row of a spot out of the panel's search. The row stays in the spot's own list.", rule: CallRule(inShow: .changes("changes the search"))) { words in
            words.rest.count == 2 ? Self.change(.hide(spot: words.rest[0], run: words.rest[1])) : nil
        },
        CommandVerb("unhide", "<id> <run>", "Puts a row hidden from the panel's search back in it.", rule: CallRule(inShow: .changes("changes the search"))) { words in
            words.rest.count == 2 ? Self.change(.unhide(spot: words.rest[0], run: words.rest[1])) : nil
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

        init(_ row: HiddenRow) {
            run = row.run
            title = row.title
            spot = row.spot
        }

        var blocks: [[(String, String?)]] {
            [[("item", run), ("title", title), ("spot", spot)]]
        }
    }

    private static func verb(of change: SearchChange) -> String {
        switch change {
        case .order: "order"
        case .turn(_, let isOn): isOn ? "on" : "off"
        case .items: "items"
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
                    let sources = await app.changeSearch(change)
                    return "The search shows \(sources.map(\.name).joined(separator: ", ")) in this order.\n"
                case .turn(let id, let isOn):
                    let source = try named(id)
                    _ = await app.changeSearch(change)
                    return "\(source.name) is \(isOn ? "in" : "out of") the search.\n"
                case .items(let id, let isOn):
                    let source = try named(id)
                    _ = await app.changeSearch(change)
                    return "The items of \(source.name) are \(isOn ? "in" : "out of") the search.\n"
                case .hide(let spot, let run):
                    let source = try named(spot)
                    let sources = await app.changeSearch(change)
                    let title = sources.first { $0.id == spot }?.hidden.first { $0.run == run }?.title ?? run
                    return "\(title) of \(source.name) is out of the search.\n"
                case .unhide(let spot, let run):
                    let source = try named(spot)
                    guard let row = source.hidden.first(where: { $0.run == run }) else {
                        throw SpotError.failed(1, "No row `\(run)` of `\(spot)` is hidden from the search. Run `openspot search hidden` to see each one.")
                    }
                    _ = await app.changeSearch(change)
                    return "\(row.title) of \(source.name) is in the search again.\n"
                }
            }
        }
    }
}
