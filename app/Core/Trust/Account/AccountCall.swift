import Foundation

public enum AccountCall: NounCall {
    case status(PrintForm)
    case make(handle: String)
    case signOut
    case sync(Bool)
    case authorization(url: String, method: String, body: String?)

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
            "Prints the Authorization header that signs one request to an https link as your account, a NIP-98 event, such as for curl. A spot signs only to a host of its [sign-in] table, with no prompt. Outside a spot it signs after Touch ID or your password.",
            rule: CallRule(use: .network, used: "signed in as you")
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.authorization(url: fit.rest[0], method: fit.value("--method")?.uppercased() ?? "GET", body: fit.value("--body"))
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

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let account = context.account else { return CommandAnswer.notRunning("account \(verb)") }
        let caller = context.caller
        if case .authorization(let url, _, _) = self, URL(string: url).flatMap(SignInHost.init(url:)) == nil {
            return { CommandAnswer(errors: "Openspot signs in only to an https link: \(url).\n", code: 2) }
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
                return try await Self.header(url, method: method, body: body, in: context.folder, by: caller, of: account)
            }
            return try PrintForm.frame.text(of: account.status())
        }
    }

    private static func header(_ url: String, method: String, body: String?, in folder: URL, by caller: Spot?, of account: Account) async throws -> String {
        guard let address = URL(string: url), let host = SignInHost(url: address) else { throw SpotError.failed(2, "Openspot signs in only to an https link: \(url).") }
        let bytes = try body.map { try Data(contentsOf: URL(fileURLWithPath: $0, relativeTo: folder)) }
        let policy = caller.map { spot in SignInPolicy(hosts: Set(spot.signInHosts.keys)) { try account.signInKey() } }
            ?? .anyHost { try await account.signing(to: "sign in to \(host.text) as you") }
        guard let header = try await policy.header(to: address, method: method, body: bytes) else {
            throw SpotError.failed(1, "\(caller?.name ?? "This spot") names no [sign-in] host \(host.text). Add \"\(host.text)\" to its [sign-in] table.")
        }
        return header + "\n"
    }
}
