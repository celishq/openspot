import Foundation

enum SearchCall: NounCall {
    case list(PrintForm)
    case order([String])
    case turn(String, isOn: Bool)
    case hidden(PrintForm)
    case hide(spot: String, run: String, isHidden: Bool)

    static let noun = CommandNoun("search", group: .app, verbs: [
        CommandVerb("list", "[--json]", "Prints an item, an item=<id> block, for each spot whose rows join the panel's search, in the search's order, each with search=true or search=false.") { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.list($0.form) : nil }
        },
        CommandVerb("order", "<id>...", "Puts the rows of these spots first in the panel's search, in this order. Each spot it leaves out follows them.", rule: CallRule(inShow: .changes("changes the search"))) { words in
            words.none ? nil : Self.order(words.rest)
        },
        CommandVerb("on", "<id>", "Puts a spot and its rows back in the panel's search.", rule: CallRule(inShow: .changes("changes the search"))) { $0.one.map { Self.turn($0, isOn: true) } },
        CommandVerb("off", "<id>", "Keeps a spot and its rows out of the panel's search.", rule: CallRule(inShow: .changes("changes the search"))) { $0.one.map { Self.turn($0, isOn: false) } },
        CommandVerb("hidden", "[--json]", "Prints an item, an item=<run> block with its spot and title, for each row hidden from the panel's search.") { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.hidden($0.form) : nil }
        },
        CommandVerb("hide", "<id> <run>", "Keeps one row of a spot out of the panel's search. The row stays in the spot's own list.", rule: CallRule(inShow: .changes("changes the search"))) { words in
            words.rest.count == 2 ? Self.hide(spot: words.rest[0], run: words.rest[1], isHidden: true) : nil
        },
        CommandVerb("unhide", "<id> <run>", "Puts a row hidden from the panel's search back in it.", rule: CallRule(inShow: .changes("changes the search"))) { words in
            words.rest.count == 2 ? Self.hide(spot: words.rest[0], run: words.rest[1], isHidden: false) : nil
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

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .list(let form):
            guard let app = context.app else { return CommandAnswer.notRunning("search list") }
            return CommandAnswer.work {
                try form.text(of: await app.searchSources().map(Listed.init))
            }
        case .order(let ids):
            guard let app = context.app else { return CommandAnswer.notRunning("search order") }
            return CommandAnswer.work {
                let known = Set(await app.searchSources().map(\.id))
                if let id = ids.first(where: { !known.contains($0) }) {
                    throw SpotError.failed(1, "No spot `\(id)` joins the search. Run `openspot search list` to see each one.")
                }
                let sources = await app.orderSearch(ids)
                return "The search shows \(sources.map(\.name).joined(separator: ", ")) in this order.\n"
            }
        case .turn(let id, let isOn):
            guard let app = context.app else { return CommandAnswer.notRunning("search \(isOn ? "on" : "off")") }
            return CommandAnswer.work {
                guard let source = await app.searchSources().first(where: { $0.id == id }) else {
                    throw SpotError.failed(1, "No spot `\(id)` joins the search. Run `openspot search list` to see each one.")
                }
                await app.setSearch(isOn, of: id)
                return isOn ? "\(source.name) is in the search.\n" : "\(source.name) is out of the search.\n"
            }
        case .hidden(let form):
            guard let app = context.app else { return CommandAnswer.notRunning("search hidden") }
            return CommandAnswer.work {
                try form.text(of: await app.hiddenRows().map(Hidden.init))
            }
        case .hide(let spot, let run, let isHidden):
            guard let app = context.app else { return CommandAnswer.notRunning("search \(isHidden ? "hide" : "unhide")") }
            return CommandAnswer.work {
                guard let source = await app.searchSources().first(where: { $0.id == spot }) else {
                    throw SpotError.failed(1, "No spot `\(spot)` joins the search. Run `openspot search list` to see each one.")
                }
                guard isHidden else {
                    guard let row = await app.hiddenRows().first(where: { $0.spot == spot && $0.run == run }) else {
                        throw SpotError.failed(1, "No row `\(run)` of `\(spot)` is hidden from the search. Run `openspot search hidden` to see each one.")
                    }
                    await app.showInSearch(row)
                    return "\(row.title) of \(source.name) is in the search again.\n"
                }
                let row = await app.hideFromSearch(run, of: spot)
                return "\(row.title) of \(source.name) is out of the search.\n"
            }
        }
    }
}
