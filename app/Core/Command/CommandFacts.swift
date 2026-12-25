struct CommandFacts: Equatable, Sendable {
    enum Read: String, Sendable {
        case works = "Works"
        case fails = "Fails"
        case dryRun = "Dry run"
    }

    enum Who: String, Sendable {
        case spots = "Any spot"
        case you = "You"
        case press = "You, or a press of your spot"
        case openspot = "Openspot"
    }

    let use: SpotUse?
    let read: Read
    let who: Who

    init(_ verb: CommandVerb) {
        use = verb.rule.use.flatMap { SpotUse.free.contains($0) ? nil : $0 }
        read = verb.rule.inShow == .free ? .works : verb.takesDryRun ? .dryRun : .fails
        who = verb.rule.flags.contains(.openToPress) ? .press : verb.rule.onlyPerson != nil ? .you : verb.rule.flags.contains(.reachesKey) ? .openspot : .spots
    }

    var line: String {
        let need = use.map { "Needs `\($0.rawValue)`." } ?? "Needs no use."
        let read = switch self.read {
        case .works: "Works in a read."
        case .fails: "Fails in a read."
        case .dryRun: "Works in a read only with `\(CommandForm.dryRunWord)`."
        }
        let who = switch self.who {
        case .spots: "Any spot can run it."
        case .you: "Only you can run it."
        case .press: "You can run it, and so can a spot when you press its button."
        case .openspot: "Only Openspot's own spots can run it."
        }
        return [need, read, who].joined(separator: " ")
    }
}
