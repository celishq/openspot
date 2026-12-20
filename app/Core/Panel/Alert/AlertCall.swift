import Foundation

enum AlertCall: NounCall {
    case addSender(String)
    case senders(PrintForm)
    case removeSender(String)
    case notify(String, Bool)

    private static let readsSenders = CallRule(use: .app, used: "read your alert senders", flags: .needsApp)
    private static let changesSenders = CallRule(use: .app, used: "changed your alert senders", inShow: .changes("changes your alert senders"), flags: .needsApp)

    static let noun = CommandNoun("alert", verbs: [
        CommandVerb("sender add", "<name>", rule: changesSenders) { $0.one.map(Self.addSender) },
        CommandVerb("sender list", "[--json]", rule: readsSenders) { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.senders($0.form) : nil }
        },
        CommandVerb("sender remove", "<name>", rule: changesSenders) { $0.one.map(Self.removeSender) },
        CommandVerb("sender notify", "<name> on|off", rule: changesSenders) { words in
            guard words.rest.count == 2, let isOn = ["on": true, "off": false][words.rest[1]] else { return nil }
            return Self.notify(words.rest[0], isOn)
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let server = AlertServer(fetch: context.places.fetch, account: context.places.account)
        switch self {
        case .addSender(let name):
            return CommandAnswer.work {
                let token = try await server.addSender(name)
                return "token=\(token)\nurl=\(server.address(of: token))\n"
            }
        case .senders(let form):
            return CommandAnswer.work { try form.text(of: await server.senders()) }
        case .removeSender(let name):
            return CommandAnswer.work {
                try await server.removeSender(name)
                return ""
            }
        case .notify(let name, let isOn):
            return CommandAnswer.work {
                try await server.notify(isOn, of: name)
                return ""
            }
        }
    }
}
