import Foundation

enum AppCall: NounCall {
    case status(PrintForm)
    case quit
    case quitOther(String)
    case restart
    case settings(at: String?)

    static let noun = CommandNoun("app", verbs: [
        CommandVerb("status", "[--json]", rule: CallRule(flags: .needsApp)) { words in
            words.form.map(Self.status)
        },
        CommandVerb("quit", "[bundle-id]", rule: CallRule(use: .app, used: "quit Openspot", inShow: .changes("ends Openspot")), otherUse: .apps) { words in
            if words.none { return Self.quit }
            return words.one.flatMap { $0.isEmpty || $0.hasPrefix("-") ? nil : Self.quitOther($0) }
        },
        CommandVerb("settings", "[--at <where>]", rule: CallRule(inShow: .changes("opens a window"), flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.settings(at: fit.value("--at"))
        },
        CommandVerb("restart", "", rule: CallRule(use: .app, used: "restarted Openspot", inShow: .changes("restarts Openspot"), flags: .needsApp)) { $0.none ? Self.restart : nil }
    ], loose: { verb, rest, _ in
        verb.words == ["quit"] && !rest.isEmpty ? quitOtherRule : nil
    })

    private static let quitOtherRule = CallRule(use: .apps, used: "asked an app to quit", inShow: .changes("asks an app to quit"))

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        if case .quitOther = self { Self.quitOtherRule } else { rule }
    }
}
