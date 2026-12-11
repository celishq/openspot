import Foundation

enum StoreCall: NounCall {
    case list(PrintForm)
    case get(String, isConfirmed: Bool, clash: SpotClash? = nil)
    case update(String?, isConfirmed: Bool)
    case revert(String, isConfirmed: Bool)
    case add(String)
    case remove(String)
    case folders(PrintForm)
    case open(String?, search: String?, file: String? = nil)
    case proposed
    case approve(String)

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
        CommandVerb("add", "<folder or link>", "Adds a folder that holds spot folders, at any depth, as a source of spots, as the Import spot does, so that store get installs them and store update keeps them up to date. A link to a public GitHub repository, such as celishq/openspot/tree/main/examples, adds each spot folder of the repository, or of its folder that the link names.", rule: CallRule(use: .spots, used: "added a store", inShow: .changes("changes your stores"))) { $0.one.map(Self.add) },
        CommandVerb("remove", "<folder or link>", "Removes a store that store add added, and deletes the copy that Openspot keeps of a GitHub store. The spots you got from it stay.", rule: CallRule(use: .spots, used: "removed a store", inShow: .changes("changes your stores"))) { $0.one.map(Self.remove) },
        CommandVerb("folders", "[--json]", "Prints the built-in store Openspot, then each store that store add added, with its name and whether its folder is found. --json prints them as JSON.", rule: CallRule(use: .spots, used: "read the stores")) { words in
            words.form.map(Self.folders)
        },
        CommandVerb("open", "[<id>] [--search <text>] [--file <spot folder or link>]", "Opens the Store, at the page of a spot when given its id, with the words of --search in its search, or at the review of the spot folder or the link to one spot of --file, which it can install.", rule: CallRule(inShow: .changes("opens the Store"))) { words in
            guard let fit = words.fit, fit.rest.count <= 1, fit.rest.isEmpty || fit.value("--file") == nil else { return nil }
            return Self.open(fit.rest.first, search: fit.value("--search"), file: fit.value("--file"))
        },
        CommandVerb("proposed", "", "Prints each proposed release of the Store, one that no admin approved yet, with its event id, spot, title, version and author. Your account signs in to the Store's relay after Touch ID, since only an admin sees a proposed release.", rule: CallRule(use: .spots, used: "read the proposed releases of the Store", flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.proposed
        },
        CommandVerb("approve", "<event>", "Approves a release by the event id that store proposed prints, signed by your account after Touch ID, so the Store lists it. Only an admin of the Store can.", rule: CallRule(use: .spots, used: "approved a release", inShow: .changes("signs an approval"), flags: .needsApp)) { $0.one.map(Self.approve) },
    ])
}
