import Foundation

public enum AccountCall: NounCall {
    case status(PrintForm)
    case make(handle: String)
    case signOut
    case sync(Bool)
    case authorization(url: URL, method: String, body: String?)

    private static let rule = CallRule(use: .account, used: "changed your account", inShow: .changes("changes your account"), flags: .reachesKey)

    static let noun = CommandNoun("account", group: .app, verbs: [
        CommandVerb("show", "[--json]", "Prints the account that signs what you share as one block: signedIn, npub, handle, since, claimed, backedUp and sync. --json prints it as JSON.") { words in
            words.form.map(Self.status)
        },
        CommandVerb("new", "<handle>", "Makes the account that signs what you publish, claims its handle on the first registry, then prints the account. A handle that the registry can't claim now stays unclaimed, and Openspot claims it at its next launch. Only Openspot's own spots can run it.", rule: rule) { words in
            words.one.map(Self.make)
        },
        CommandVerb("sign-out", "", "Removes the key from this Mac, and from iCloud Keychain when it is kept there, after Touch ID or your password. Only Openspot's own spots can run it.", rule: rule) { words in
            words.none ? Self.signOut : nil
        },
        CommandVerb("sync", "on|off", "Keeps the key in iCloud Keychain, or only on this Mac, after Touch ID or your password, then prints the account. Only Openspot's own spots can run it.", rule: rule) { words in
            words.one.flatMap { ["on": true, "off": false][$0] }.map(Self.sync)
        },
        CommandVerb(
            "authorization", "[--method method] [--body file] <url>",
            "Prints the Authorization header that signs one request to an https link as your account, a NIP-98 event, such as for curl. --body - reads the body from stdin. A spot signs only to a host of its [sign-in] table, with no prompt. Outside a spot it signs with no prompt to a host that an installed spot names in [sign-in], and after Touch ID or your password to any other.",
            rule: CallRule(use: .network, used: "signed in as you")
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1, let url = URL(string: fit.rest[0]) else { return nil }
            return Self.authorization(url: url, method: fit.value("--method")?.uppercased() ?? "GET", body: fit.value("--body"))
        }
    ])

    private var verb: String {
        switch self {
        case .status: "show"
        case .make: "new"
        case .signOut: "sign-out"
        case .sync: "sync"
        case .authorization: "authorization"
        }
    }

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        var rule = rule
        if case .authorization(_, _, "-") = self { rule.flags.insert(.readsInput) }
        return rule
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let account = context.account else { return CommandAnswer.notRunning("account \(verb)") }
        let caller = context.caller
        if case .authorization(let url, _, _) = self, SignInHost(url: url) == nil {
            return { CommandAnswer(errors: SignInRefusal.notHttps(url.absoluteString).reason + "\n", code: 2) }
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
            case .authorization(let url, let method, let body):
                let bytes: Data? = switch body {
                case nil: nil
                case "-": await context.stdin.bytes()
                case let file?: try Data(contentsOf: URL(fileURLWithPath: file, relativeTo: context.folder))
                }
                do {
                    let installed = Set(((try? context.places.spots.scan())?.spots ?? []).flatMap(\.signInHosts.keys))
                    return try await SignInPolicy(caller: caller, account: account, installed: installed).header(to: url, method: method, body: bytes) + "\n"
                } catch let refusal as SignInRefusal {
                    throw SpotError.failed(1, refusal.reason)
                }
            }
            return try PrintForm.frame.text(of: account.status())
        }
    }
}
