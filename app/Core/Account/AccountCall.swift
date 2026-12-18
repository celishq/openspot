import Foundation

public enum AccountCall: NounCall {
    case status(PrintForm)
    case make(handle: String)
    case signOut
    case sync(Bool)
    case authorize(url: URL, method: String, body: String?)
    case allow(server: String)
    case revoke(server: String)

    private static let rule = CallRule(use: .account, used: "changed your account", inShow: .changes("changes your account"), flags: .reachesKey)
    private static let serverRule = CallRule(
        use: .network, used: "changed the servers you sign in to", inShow: .changes("changes the servers you sign in to"),
        onlyPerson: "cannot sign you in to a server. Only you can, with `openspot account allow` in Terminal."
    )

    static let noun = CommandNoun("account", verbs: [
        CommandVerb("show", "[--json]") { words in
            words.form.map(Self.status)
        },
        CommandVerb("new", "<handle>", rule: rule) { words in
            words.one.map(Self.make)
        },
        CommandVerb("sign-out", "", rule: rule) { words in
            words.none ? Self.signOut : nil
        },
        CommandVerb("sync", "on|off", rule: rule) { words in
            words.one.flatMap { ["on": true, "off": false][$0] }.map(Self.sync)
        },
        CommandVerb(
            "authorize", "[--method method] [--body file] <url>",
            rule: CallRule(use: .network, used: "signed in as you")
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1, let url = URL(string: fit.rest[0]) else { return nil }
            return Self.authorize(url: url, method: fit.value("--method")?.uppercased() ?? "GET", body: fit.value("--body"))
        },
        CommandVerb("allow", "<server>", rule: serverRule) { words in
            words.one.map(Self.allow)
        },
        CommandVerb("revoke", "<server>", rule: serverRule) { words in
            words.one.map(Self.revoke)
        }
    ])

    private var verb: String {
        switch self {
        case .status: "show"
        case .make: "new"
        case .signOut: "sign-out"
        case .sync: "sync"
        case .authorize: "authorize"
        case .allow: "allow"
        case .revoke: "revoke"
        }
    }

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        var rule = rule
        if case .authorize(_, _, "-") = self { rule.flags.insert(.readsInput) }
        return rule
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        if let work = serverWork(in: context.places.config) { return work }
        guard let account = context.account else { return CommandAnswer.notRunning("account \(verb)") }
        let caller = context.caller
        if case .authorize(let url, _, _) = self, AuthorizedHost(url: url, local: OpenspotServers.of() == .local) == nil {
            return { CommandAnswer(errors: AuthorizationRefusal.notHttps(url.absoluteString).reason + "\n", code: 2) }
        }
        return CommandAnswer.work {
            switch self {
            case .status(let form):
                return try form.text(of: account.status())
            case .make(let handle):
                try account.admit(caller)
                try await account.make(handle: handle)
            case .signOut:
                try account.admit(caller)
                try await account.signOut()
            case .sync(let isOn):
                try account.admit(caller)
                try await account.sync(isOn)
            case .authorize(let url, let method, let body):
                let bytes: Data? = switch body {
                case nil: nil
                case "-": await context.stdin.bytes()
                case let file?: try Data(contentsOf: URL(fileURLWithPath: file, relativeTo: context.folder))
                }
                do {
                    return try await Authorization(caller: caller, account: account, installed: context.installedHosts()).header(to: url, method: method, body: bytes) + "\n"
                } catch let refusal as AuthorizationRefusal {
                    throw SpotError.failed(1, refusal.reason)
                }
            case .allow, .revoke:
                break
            }
            return try PrintForm.frame.text(of: account.status())
        }
    }

    private func serverWork(in config: ConfigFile) -> CommandAPI.Work? {
        let text: String
        let isAllowed: Bool
        switch self {
        case .allow(let server): (text, isAllowed) = (server, true)
        case .revoke(let server): (text, isAllowed) = (server, false)
        default: return nil
        }
        guard let host = Server(text: text).flatMap({ AuthorizedHost(text: $0.host) })?.text else {
            return { CommandAnswer(errors: "Openspot signs in only to a server over https, or http on localhost, such as example.com, and got \(text).\n", code: 2) }
        }
        return CommandAnswer.work {
            try config.change { $0.set(signedServers: $0.signedServers.filter { $0 != host } + (isAllowed ? [host] : [])) }
            return isAllowed ? "Openspot signs in as you to \(host).\n" : "Openspot reads \(host) as anyone.\n"
        }
    }
}
