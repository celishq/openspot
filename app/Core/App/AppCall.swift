import Foundation

enum AppCall: NounCall {
    case status(PrintForm)
    case list(of: String?, PrintForm)
    case quit
    case quitApp(String)
    case restart
    case settings(at: String?)

    static let noun = CommandNoun("app", verbs: [
        CommandVerb("status", "[--json]", rule: CallRule(flags: .needsApp)) { words in
            words.form.map(Self.status)
        },
        CommandVerb("list", "[--json] [app]", rule: CallRule(used: "read the open apps", flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.count <= 1, fit.rest.first?.isEmpty != true else { return nil }
            return Self.list(of: fit.rest.first, fit.form)
        },
        CommandVerb(
            "quit", "[app]",
            rule: CallRule(use: .app, used: "quit Openspot", inShow: .changes("ends Openspot")),
            valued: CallRule(use: .apps, used: "asked an app to quit", inShow: .changes("asks an app to quit"))
        ) { words in
            if words.none { return Self.quit }
            return words.one.flatMap { $0.isEmpty || $0.hasPrefix("-") ? nil : Self.quitApp($0) }
        },
        CommandVerb("settings", "[--at <where>]", rule: CallRule(inShow: .changes("opens a window"), flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.settings(at: fit.value("--at"))
        },
        CommandVerb("restart", "", rule: CallRule(use: .app, used: "restarted Openspot", inShow: .changes("restarts Openspot"), flags: .needsApp)) { $0.none ? Self.restart : nil }
    ])
}
