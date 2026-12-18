import Foundation

enum ServerCall: NounCall {
    case list
    case add(String, authorizes: Bool)
    case remove(String)

    private static let rule = CallRule(
        use: .network, used: "changed your servers", inShow: .changes("changes your servers"),
        onlyPerson: "cannot change your servers. Only you can, in Remote spots or with `openspot server` in Terminal."
    )

    static let noun = CommandNoun("server", verbs: [
        CommandVerb("list", "") { $0.none ? Self.list : nil },
        CommandVerb("add", "<server> [--authorize]", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.add(fit.rest[0], authorizes: fit.has("--authorize"))
        },
        CommandVerb("remove", "<server>", rule: rule) { $0.one.map(Self.remove) }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let config = context.places.config
        switch self {
        case .list:
            return CommandAnswer.work { config.read().servers.map(\.text).joined(separator: "\n") }
        case .add(let text, let authorizes):
            guard let host = Self.host(of: text) else { return Self.refusal(of: text) }
            return CommandAnswer.work {
                try config.change { $0.keep(KeptServer(host: host, authorizes: authorizes)) }
                return authorizes ? "Openspot reads \(host.text) authorized as you.\n" : "Openspot reads \(host.text) as anyone.\n"
            }
        case .remove(let text):
            guard let host = Self.host(of: text) else { return Self.refusal(of: text) }
            return CommandAnswer.work {
                try config.change { $0.forget(server: host) }
                return "Removed the server \(host.text).\n"
            }
        }
    }

    private static func host(of text: String) -> AuthorizedHost? {
        Server(text: text).flatMap { AuthorizedHost(text: $0.host) }
    }

    private static func refusal(of text: String) -> CommandAPI.Work {
        { CommandAnswer(errors: "Openspot reads a server only over https, or http on localhost, such as example.com, and got \(text).\n", code: 2) }
    }
}
