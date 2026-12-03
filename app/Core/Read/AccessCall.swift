import Foundation

enum AccessCall: NounCall {
    case list
    case ask(String)
    case grant(String?, end: Bool)
    case askStep

    static let noun = CommandNoun("access", group: .mac, verbs: [
        CommandVerb(
            "list", "", "Prints an item=<id> record for each macOS access that a spot can need, with title=, access=, the spots= that are on and need it for a call they make, and maybe= those that need it only for some forms of a call. Then it prints app=, path= and access= for each app that Openspot reads. An access is allowed, denied, unasked, or unknown, as for an app that is closed. The record of the selected text has app=accessibility.",
            rule: ReadSources.rule
        ) { $0.none ? Self.list : nil },
        CommandVerb(
            "ask", "<app|accessibility>", "Asks macOS for Openspot's access to the app, or to Accessibility, when the person has not chosen yet, and prints its record.",
            rule: CallRule(use: .read, used: "asked for access to read", inShow: .waits, flags: .needsApp)
        ) { $0.one.map(Self.ask) },
        CommandVerb(
            "grant", "[id] [--ask] [--end]", "With a spot, opens the panel's ask, which walks you through each macOS access that it lacks, one at a time. With an access, such as screen, it walks you through that one. --ask asks macOS for the step it waits on, which shows macOS's own question or its switch in System Settings. With none, it prints the guided grant that runs as one block: item=grant, the spot=, its steps=, the step= it waits on with the place= of its switch in System Settings, why= the spot needs it, from its [descriptions] or else a line of the access, the steps it is done= with, and restart=true when the step needs Openspot to start again. It prints nothing when none runs. --end ends it.",
            rule: CallRule(use: .spots, used: "used the guided grant", flags: .needsApp)
        ) { words in
            guard let fit = words.fit, fit.rest.count <= 1, fit.rest.isEmpty || !fit.has("--end") && !fit.has("--ask") else { return nil }
            if fit.has("--ask") { return fit.has("--end") ? nil : Self.askStep }
            return Self.grant(fit.rest.first, end: fit.has("--end"))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let config = context.places.config
        return switch self {
        case .list: list(in: context)
        case .grant(let spot?, _): grant(spot, in: context)
        case .grant(nil, let end): grant(end: end, in: context)
        case .askStep: askStep(in: context)
        case .ask(let app): ReadSources.work(in: context, asks: true) { sources, _ in await sources.access(of: app, browsers: config.read().browsers, asks: true) }
        }
    }

    private func askStep(in context: CallContext) -> CommandAPI.Work {
        guard let app = context.app else { return CommandAnswer.notRunning("access grant --ask") }
        return CommandAnswer.work {
            await app.askGrant()
            return ""
        }
    }

    private func grant(end: Bool, in context: CallContext) -> CommandAPI.Work {
        guard let app = context.app else { return CommandAnswer.notRunning("access grant") }
        return CommandAnswer.work {
            if end { await app.endGrant() }
            return await app.grant()?.text ?? ""
        }
    }

    private func grant(_ id: String, in context: CallContext) -> CommandAPI.Work {
        guard let app = context.app else { return CommandAnswer.notRunning("access grant \(id)") }
        let (places, mac, access, runs) = (context.places, context.mac, context.api.system, context.runs)
        return CommandAnswer.work {
            let config = places.config.read()
            let found = try places.spots.scan().scripts.first(where: { $0.id == id })
            let statuses = await access.read(from: mac, browsers: config.browsers).statuses
            guard let spot = found else {
                guard let asked = MacAccess(rawValue: id) else {
                    throw SpotError.failed(1, "Openspot has no spot or access `\(id)`. Run `openspot spot list` or `openspot access list` to see each one.")
                }
                guard statuses[asked] != .allowed else { return "Openspot has \(asked.title).\n" }
                guard await app.grant(nil, needs: [asked]) else { throw SpotError.failed(1, "Openspot can't ask you now. Run this again once it runs.") }
                return "Openspot asks you for \(asked.title).\n"
            }
            let last = (runs?.usage.lastUses ?? StatsLog.readLastUses(in: places.stats))[id] ?? [:]
            let standing = SpotStanding(spot, statuses: statuses, last: last, refused: [:])
            let needs = MacAccess.allCases.filter((standing.missing + standing.lockedActions.values.flatMap(\.self)).contains)
            guard !needs.isEmpty else { return "\(spot.name) has each macOS access it needs.\n" }
            guard await app.grant(id, needs: needs) else { throw SpotError.failed(1, "Openspot can't ask you now. Run this again once it runs.") }
            return "Openspot asks you for \(MacAccess.names(AccessGrant(spot: id, steps: needs).steps)).\n"
        }
    }

    private func list(in context: CallContext) -> CommandAPI.Work {
        let api = context.api
        return ReadSources.work(in: context, asks: false) { _, _ in
            let read = try await api.accessList()
            return read.list.blocks + read.apps
        }
    }
}
