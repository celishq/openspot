import Foundation

public enum SpotCall: NounCall {
    case new(name: String, starter: NewSpot)
    case run(id: String, arguments: [String], isDryRun: Bool = false)
    case log(String)
    case build(String)
    case test(String)
    case actions(String?)
    case stats(days: Int, spot: String?, format: Stats.Form, byVersion: Bool = false)
    case show(String)
    case list(core: Bool, form: PrintForm)
    case add(String?, isConfirmed: Bool, clash: SpotClash?)
    case browse(String)
    case remove(String)
    case allow(String, use: String)
    case open(String, query: String?)
    case push(String, route: String?, title: String?, replace: Bool)
    case pop(String, all: Bool)
    case choose(String)
    case act(CardAct, String)
    case review(String)
    case verify(String)
    case publish(String, store: String?)

    private static let folder = "changes your spots folder"
    private static let panel = "opens the panel"
    private static let window = "opens a window"

    static let noun = CommandNoun("spot", verbs: [
        CommandVerb("new", "<name> [--from <kind>]", rule: CallRule(use: .spots, used: "wrote a new spot")) { words in
            guard let fit = words.fit, fit.rest.count == 1, let starter = fit.value("--from").map({ NewSpot(rawValue: $0) }) ?? .button else { return nil }
            return Self.new(name: fit.rest[0], starter: starter)
        },
        CommandVerb("run", "<id> [call] [--dry-run] [value]...", rule: CallRule(use: .spots, used: "ran a spot", flags: .startsScripts)) { words in
            let rest = words.rest.filter { $0 != CommandForm.dryRunWord }
            return rest.first.map { Self.run(id: $0, arguments: Array(rest.dropFirst()), isDryRun: rest.count < words.rest.count) }
        },
        CommandVerb("build", "<id | folder>", rule: CallRule(use: .spots, used: "built a spot")) { $0.one.map(Self.build) },
        CommandVerb("test", "<id | folder>", rule: CallRule(use: .spots, used: "tested a spot", flags: .startsScripts)) { $0.one.map(Self.test) },
        CommandVerb("actions", "[id]") { words in
            words.fit.flatMap { $0.rest.count <= 1 ? Self.actions($0.rest.first) : nil }
        },
        CommandVerb("log", "<id>", rule: CallRule(use: .spots, used: "read the calls of a spot")) { $0.one.map(Self.log) },
        CommandVerb(
            "stats", "[--days <n>] [--spot <id>] [--by version] [--json | --openmetrics]") { $0.fit.flatMap(stats) },
        CommandVerb(
            "list", "[--core] [--json]") { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.list(core: $0.has("--core"), form: $0.form) : nil }
        },
        CommandVerb("browse", "<server | address of a spot on a server>", rule: CallRule(use: .network, used: "listed the spots of a server")) { $0.one.map(Self.browse) },
        CommandVerb(
            "add", "[git url | folder | file.spot | file.setup | link to one spot | address of a spot on a server] [--name <words>] [--yes] [--replace | --keep-both]",
            rule: CallRule(use: .spots, used: "added a spot", inShow: .changes(folder))
        ) { words in
            guard let fit = words.fit, fit.rest.count <= 1, !(fit.has("--replace") && fit.has("--keep-both")) else { return nil }
            let clash: SpotClash? = fit.has("--replace") ? .replace : fit.has("--keep-both") ? .keepBoth : nil
            guard clash == nil || fit.rest.first.map({ StoreSource.namesOneSpot($0) || SetupFile.isFile($0) }) == true else { return nil }
            guard let name = fit.value("--name") else { return Self.add(fit.rest.first, isConfirmed: fit.has("--yes"), clash: clash) }
            guard let address = fit.rest.first, let remote = try? RemoteSpot(text: address) else { return nil }
            return Self.add(SpotSource.remoteSpot(remote, title: name).text, isConfirmed: fit.has("--yes"), clash: clash)
        },
        CommandVerb(
            "allow", "<id> <use>",
            rule: CallRule(use: .spots, used: "allowed a use of a spot", inShow: .changes("changes what a spot can do"), onlyPerson: "cannot allow a use. Only you can, with `openspot spot allow` in Terminal.")
        ) { words in
            guard let fit = words.fit, fit.rest.count == 2 else { return nil }
            return Self.allow(fit.rest[0], use: fit.rest[1])
        },
        CommandVerb("remove", "<id>", rule: CallRule(use: .spots, used: "removed a spot", inShow: .changes(folder))) { $0.one.map(Self.remove) },
        CommandVerb("open", "<id> [--select] [--query <text>]", rule: CallRule(inShow: .changes(panel), flags: [.needsApp, .needsPanel])) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return fit.has("--select") ? Self.show(fit.rest[0]) : Self.open(fit.rest[0], query: fit.value("--query"))
        },
        CommandVerb("push", "<id> [page] [--replace] [--title <words>]", rule: CallRule(inShow: .changes(panel), flags: .needsPanel)) { $0.fit.flatMap(push) },
        CommandVerb("pop", "<id> [--all]", rule: CallRule(inShow: .changes("moves the panel"))) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.pop(fit.rest[0], all: fit.has("--all"))
        },
        CommandVerb("choose", "<id>", rule: CallRule(inShow: .changes(window))) { $0.one.map(Self.choose) },
        act(.float, rule: CallRule(inShow: .changes(window), flags: .needsPanel)),
        act(.edit, rule: CallRule(use: .spots, used: "opened the file of a spot", inShow: .changes(window), flags: .needsPanel)),
        act(.prompt, rule: CallRule(use: .spots, used: "copied a prompt to change a spot", inShow: .changes(window))),
        act(.share, rule: CallRule(use: .spots, used: "shared a spot", inShow: .changes(window))),
        act(.stop, rule: CallRule(use: .spots, used: "stopped the work of a spot", inShow: .changes(window))),
        act(.delete, rule: CallRule(use: .spots, used: "deleted a spot", inShow: .changes(folder))),
        CommandVerb("verify", "<file.spot | folder>") { $0.one.map(Self.verify) },
        CommandVerb(
            "publish", "<id | folder> [<folder>] [--store]",
            rule: CallRule(use: .spots, used: "published a spot", inShow: .changes("signs a spot"), flags: .needsApp, onlyPerson: "cannot publish a spot. Only you can, with `openspot spot publish` in Terminal.")
        ) { words in
            guard let fit = words.fit, (1...2).contains(fit.rest.count) else { return nil }
            guard fit.rest.count == (fit.has("--store") ? 1 : 2) else { return CallFault.refused("Give a folder, or --store to publish to the Store, but not both.") }
            return Self.publish(fit.rest[0], store: fit.rest.dropFirst().first)
        },
        CommandVerb("review", "<id>", rule: CallRule(inShow: .changes(panel), flags: .needsApp)) { $0.one.map(Self.review) }
    ])

    var reached: ReachedSpots {
        switch self {
        case .run(let id, _, _), .log(let id), .build(let id), .test(let id), .show(let id), .remove(let id), .allow(let id, _), .open(let id, _), .push(let id, _, _, _), .pop(let id, _),
             .choose(let id), .act(_, let id), .review(let id), .publish(let id, _), .actions(let id?), .stats(_, let id?, _, _), .new(let id, _): .one(id)
        case .add, .actions(nil), .stats(_, nil, _, _), .list: .every
        case .browse, .verify: .none
        }
    }

    private static func act(_ act: CardAct, rule: CallRule) -> CommandVerb {
        CommandVerb(act.rawValue, "<id>", rule: rule) { words in words.one.map { Self.act(act, $0) } }
    }

    private static func stats(_ words: CommandForm.Words) -> SpotCall? {
        guard words.rest.isEmpty, words.value("--by").map({ $0 == "version" }) ?? true else { return nil }
        guard let days = words.value("--days").map({ Int($0).flatMap { $0 > 0 ? min($0, StatsLog.keptDays) : nil } }) ?? 1 else { return nil }
        let isMetrics = words.has(Stats.Form.metricsWord)
        guard !(isMetrics && words.form == .json) else { return nil }
        return .stats(days: days, spot: words.value(CallWords.spotWord), format: isMetrics ? .metrics : words.form == .json ? .json : .frame, byVersion: words.has("--by"))
    }

    private static func push(_ words: CommandForm.Words) -> SpotCall? {
        guard let id = words.rest.first, words.rest.count <= 2 else { return nil }
        return .push(id, route: words.rest.dropFirst().first, title: words.value("--title"), replace: words.has("--replace"))
    }
}
