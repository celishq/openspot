import Foundation

enum AccessCall: NounCall {
    case list
    case ask(String)
    case grant(String?, end: Bool)
    case next

    static let noun = CommandNoun("access", verbs: [
        CommandVerb(
            "list", "",
            rule: ReadSources.rule
        ) { $0.none ? Self.list : nil },
        CommandVerb(
            "ask", "<app|accessibility>",
            rule: CallRule(use: .context, used: "asked for permission to read", inShow: .waits, flags: .needsApp)
        ) { $0.one.map(Self.ask) },
        CommandVerb(
            "grant", "[id] [--next] [--end]",
            rule: CallRule(use: .spots, used: "used the guided grant", flags: .needsApp)
        ) { words in
            guard let fit = words.fit, fit.rest.count <= 1, fit.rest.isEmpty || !fit.has("--end") && !fit.has("--next") else { return nil }
            if fit.has("--next") { return fit.has("--end") ? nil : Self.next }
            return Self.grant(fit.rest.first, end: fit.has("--end"))
        }
    ])

    var reached: ReachedSpots {
        switch self {
        case .grant(let id?, _): .one(id)
        case .grant(nil, end: false): .every
        case .grant(nil, end: true), .next, .list, .ask: .none
        }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let config = context.places.config
        return switch self {
        case .list: list(in: context)
        case .grant(let spot?, _): grant(spot, in: context)
        case .grant(nil, let end): grant(end: end, in: context)
        case .next: next(in: context)
        case .ask(let app): ReadSources.work(in: context, asks: true) { sources, _ in await sources.access(of: app, browsers: config.read().browsers, asks: true) }
        }
    }

    private func next(in context: CallContext) -> CommandAPI.Work {
        guard let app = context.app else { return CommandAnswer.notRunning("access grant --next") }
        return CommandAnswer.work {
            await app.nextGrantStep()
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
        let (places, mac, access) = (context.places, context.mac, context.api.system)
        return CommandAnswer.work {
            let config = places.config.read()
            let found = try places.spots.scan().scripts.first(where: { $0.id == id })
            let statuses = await access.read(from: mac, browsers: config.browsers).statuses
            guard let spot = found else {
                guard let asked = MacAccess(rawValue: id) else {
                    throw SpotError.failed(1, "Openspot has no spot or permission `\(id)`. Run `openspot spot list` or `openspot access list` to see each one.")
                }
                guard statuses[asked] != .allowed else { return "Openspot has \(asked.title).\n" }
                guard await app.grant(nil, needs: [asked]) else { throw SpotError.failed(1, "Openspot can't ask you now. Run this again once it runs.") }
                return "Openspot asks you for \(asked.title).\n"
            }
            let needs = AccessLock(spot, statuses: statuses, refused: [:]).all
            guard !needs.isEmpty else { return "\(spot.name) has each macOS permission it needs.\n" }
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
