import Foundation

struct OpenFilesCall: NounCall {
    let targets: [String]
    let reveals: Bool

    static let noun = CommandNoun("open", verbs: [
        CommandVerb("", form, rule: rule) { OpenFilesCall($0) }
    ])

    static let form = "<target>... [--reveal]"
    static let rule = CallRule(used: "opened a file", inShow: .changes("opens a file"))
    private static let revealWord = "--reveal"
    private static let settings = "x-apple.systempreferences"

    init?(_ words: CallWords) {
        guard let fit = words.fit else { return nil }
        targets = fit.rest.filter { $0 != Self.revealWord }
        reveals = fit.has(Self.revealWord) || fit.rest.contains(Self.revealWord)
        guard !targets.isEmpty else { return nil }
    }

    var links: [String] {
        targets.filter { Self.scheme(of: $0).map { $0 != Self.settings && $0 != "file" } ?? false }
    }

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        guard !links.isEmpty else { return rule }
        var rule = rule
        rule.use = .open
        rule.used = "opened a link"
        return rule
    }

    static func scheme(of target: String) -> String? {
        target.wholeMatch(of: /([A-Za-z][A-Za-z0-9+.\-]*):.*/.dotMatchesNewlines()).map { $0.output.1.lowercased() }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        if let refusal = links.lazy.compactMap({ context.caller?.pageRefusal($0) }).first { return { CommandAnswer(errors: refusal + "\n", code: 1) } }
        let act = reveals ? context.mac.revealFiles : context.mac.openFiles
        let found = targets.map { target -> (url: URL?, path: SpotPath?) in
            switch Self.scheme(of: target) {
            case nil: (nil, SpotPath(target, in: context))
            case "file": (nil, URL(string: target).map { SpotPath($0.path, in: context) })
            default: (URL(string: target), nil)
            }
        }
        let targets = targets
        return CommandAnswer.work {
            let urls = try zip(targets, found).map { target, found in
                if let url = found.url { return url }
                guard let path = found.path else { throw SpotError.fault("Openspot cannot open \(target), since it isn't a link.") }
                guard FileManager.default.fileExists(atPath: path.url.path) else { throw SpotError.fault(path.missing) }
                return path.url
            }
            let act = try Mac.part(act, "Finder")
            try await act(urls)
            return ""
        }
    }
}
