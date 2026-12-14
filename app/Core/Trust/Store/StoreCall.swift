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
    case remove(String, account: String?, reason: String)

    static let noun = CommandNoun("store", group: .build, verbs: [
        CommandVerb("list", "[--json]", "Prints each spot of the store, and whether you have it. --json prints them as JSON.", rule: CallRule(use: .spots, used: "read the store")) { words in
            words.form.map(Self.list)
        },
        CommandVerb("get", "<id> [--yes] [--replace] [--keep-both]", "Installs a spot of a store: copies its folder into your spots folder, where search finds it, off the panel. A spot that uses something, runs by itself or can do more prints its review and needs --yes. When your spots have its id, --replace moves yours to the Trash first, and --keep-both installs it under a new id, such as ports-2.", rule: CallRule(use: .spots, used: "installed a spot", inShow: .changes("changes your spots"))) { words in
            guard let fit = words.fit, fit.rest.count == 1, !(fit.has("--replace") && fit.has("--keep-both")) else { return nil }
            let clash: SpotClash? = fit.has("--replace") ? .replace : fit.has("--keep-both") ? .keepBoth : nil
            return Self.get(fit.rest[0], isConfirmed: fit.has("--yes"), clash: clash)
        },
        CommandVerb("update", "[<id>] [--yes]", "Updates a spot that store get installed to the newest version of its store, or each such spot with no id. An update that asks for a new use, binding or power prints only what it adds and needs --yes. A spot you edited takes no update.", rule: CallRule(use: .spots, used: "updated a spot", inShow: .changes("changes your spots"))) { words in
            guard let fit = words.fit, fit.rest.count <= 1 else { return nil }
            return Self.update(fit.rest.first, isConfirmed: fit.has("--yes"))
        },
        CommandVerb("revert", "<id> [--yes]", "Moves a spot you edited to the Trash and installs the version of its store in its place. Its data stays. A version that asks for a new use, binding or power prints only what it adds and needs --yes.", rule: CallRule(use: .spots, used: "reverted a spot", inShow: .changes("changes your spots"))) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.revert(fit.rest[0], isConfirmed: fit.has("--yes"))
        },
        CommandVerb("add", "<folder or link>", "Adds nothing, since the relay store is Openspot's only store. It says to import the spots of a folder or a GitHub link with store open --file.", rule: CallRule(use: .spots, used: "added a store")) { $0.one.map(Self.add) },
        CommandVerb("open", "[<id> | <event>] [--search <text>] [--file <folder or link>]", "Opens the Store, at the page of a spot when given its id, at the page of a proposed release when given its event id, with Approve and Reject for an admin, and prints the folder of its files, with the words of --search in its search, or at the review of --file: a folder of spots, a spot folder, a link to one spot, or a link to a public GitHub repository or a folder in it, whose spots Openspot reads or fetches once and lists. Get installs a spot after its review, and Openspot never reads the folder or GitHub again for an update.", rule: CallRule(inShow: .changes("opens the Store"))) { words in
            guard let fit = words.fit, fit.rest.count <= 1, fit.rest.isEmpty || fit.value("--file") == nil else { return nil }
            return Self.open(fit.rest.first, search: fit.value("--search"), file: fit.value("--file"))
        },
        CommandVerb("proposed", "[--json]", "Prints each proposed release of the Store, one that no admin approved or rejected yet, with its event id, spot, title, version, author and whether it has tests. Your account signs in to the Store's relay, since only an admin sees a proposed release. --json prints them as JSON, each with the time it was proposed.", rule: CallRule(use: .spots, used: "read the proposed releases of the Store", flags: .needsApp)) { words in
            words.form.map(Self.proposed)
        },
        CommandVerb("releases", "[--json]", "Prints the newest release of each of your spots in the Store, with its spot, title, version, state and event id: waiting, approved, or rejected with the admin's reason last. Your account signs in to the Store's relay, with no Touch ID.", rule: CallRule(use: .spots, used: "read your releases in the Store", flags: .needsApp)) { words in
            words.form.map(Self.releases)
        },
        CommandVerb("approve", "<event>", "Approves a release by the event id that store proposed prints, signed by your account after Touch ID, so the Store lists it, also after a rejection. Only an admin of the Store can.", rule: CallRule(use: .spots, used: "approved a release", inShow: .changes("signs an approval"), flags: .needsApp)) { $0.one.map(Self.approve) },
        CommandVerb("reject", "<event> <reason>", "Rejects a release by its event id, signed by your account after Touch ID, so the Store doesn't list it and its author reads the reason. An approval after it lists the release again. Only an admin of the Store can.", rule: CallRule(use: .spots, used: "rejected a release", inShow: .changes("signs a rejection"), flags: .needsApp)) { words in
            guard words.rest.count == 2, !words.rest[1].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return Self.reject(words.rest[0], reason: words.rest[1])
        },
        CommandVerb("remove", "<spot> [<reason>] [--account <id>]", "Removes a spot from the Store, each of its releases up to the newest, signed by your account after Touch ID. Its owner can, and an admin can with a reason its owner reads. Copies already installed stay. A new version is listed again once an admin approves it.", rule: CallRule(use: .spots, used: "removed a spot from the Store", inShow: .changes("signs a removal"), flags: .needsApp)) { words in
            guard let fit = words.fit, (1...2).contains(fit.rest.count) else { return nil }
            return Self.remove(fit.rest[0], account: fit.value("--account"), reason: fit.rest.count == 2 ? fit.rest[1] : "")
        },
    ])
}
