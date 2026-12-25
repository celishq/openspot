import Foundation

enum StoreCall: NounCall {
    case list(PrintForm)
    case get(String, isConfirmed: Bool, clash: SpotClash? = nil)
    case update(String?, isConfirmed: Bool)
    case revert(String, isConfirmed: Bool)
    case add(String)
    case open(String?, search: String?, file: String? = nil)
    case proposed(PrintForm)
    case releases(PrintForm)
    case approve(String)
    case reject(String, reason: String)
    case remove(String, reason: String)

    static let noun = CommandNoun("store", verbs: [
        CommandVerb("list", "[--json]", rule: CallRule(use: .spots, used: "read the store")) { words in
            words.form.map(Self.list)
        },
        CommandVerb("get", "<id> [--yes] [--replace] [--keep-both]", rule: CallRule(use: .spots, used: "installed a spot", inShow: .changes("changes your spots"))) { words in
            guard let fit = words.fit, fit.rest.count == 1, !(fit.has("--replace") && fit.has("--keep-both")) else { return nil }
            let clash: SpotClash? = fit.has("--replace") ? .replace : fit.has("--keep-both") ? .keepBoth : nil
            return Self.get(fit.rest[0], isConfirmed: fit.has("--yes"), clash: clash)
        },
        CommandVerb("update", "[<id>] [--yes]", rule: CallRule(use: .spots, used: "updated a spot", inShow: .changes("changes your spots"))) { words in
            guard let fit = words.fit, fit.rest.count <= 1 else { return nil }
            return Self.update(fit.rest.first, isConfirmed: fit.has("--yes"))
        },
        CommandVerb("revert", "<id> [--yes]", rule: CallRule(use: .spots, used: "reverted a spot", inShow: .changes("changes your spots"))) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.revert(fit.rest[0], isConfirmed: fit.has("--yes"))
        },
        CommandVerb("add", "<folder or link>", rule: CallRule(use: .spots, used: "added a store")) { $0.one.map(Self.add) },
        CommandVerb("open", "[<id> | <event>] [--search <query>] [--file <folder or link>]", rule: CallRule(inShow: .changes("opens the Store"), flags: .needsPanel)) { words in
            guard let fit = words.fit, fit.rest.count <= 1, fit.rest.isEmpty || fit.value("--file") == nil else { return nil }
            return Self.open(fit.rest.first, search: fit.value("--search"), file: fit.value("--file"))
        },
        CommandVerb("proposed", "[--json]", rule: CallRule(use: .spots, used: "read the proposed releases of the Store", flags: .needsApp)) { words in
            words.form.map(Self.proposed)
        },
        CommandVerb("releases", "[--json]", rule: CallRule(use: .spots, used: "read your releases in the Store", flags: .needsApp)) { words in
            words.form.map(Self.releases)
        },
        CommandVerb("approve", "<event>", rule: CallRule(use: .spots, used: "approved a release", inShow: .changes("signs an approval"), flags: .needsApp)) { $0.one.map(Self.approve) },
        CommandVerb("reject", "<event> <reason>", rule: CallRule(use: .spots, used: "rejected a release", inShow: .changes("signs a rejection"), flags: .needsApp)) { words in
            guard words.rest.count == 2, !words.rest[1].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return Self.reject(words.rest[0], reason: words.rest[1])
        },
        CommandVerb("remove", "<spot> [<reason>]", rule: CallRule(use: .spots, used: "removed a spot from the Store", inShow: .changes("signs a removal"), flags: .needsApp)) { words in
            guard (1...2).contains(words.rest.count) else { return nil }
            return Self.remove(words.rest[0], reason: words.rest.count == 2 ? words.rest[1] : "")
        },
    ])

    var reached: ReachedSpots {
        switch self {
        case .get(let id, _, _), .update(let id?, _), .revert(let id, _), .open(let id?, _, _), .remove(let id, _): .one(id)
        case .update(nil, _), .approve, .reject: .every
        case .list, .add, .open(nil, _, _), .proposed, .releases: .none
        }
    }
}
