import Foundation

enum AppsCall: NounCall {
    case list(of: String?, PrintForm)
    case quit(String)

    static let quitRule = CallRule(use: .apps, used: "asked an app to quit", inShow: .changes("asks an app to quit"))

    static let noun = CommandNoun("apps", verbs: [
        CommandVerb("list", "[--json] [app]", rule: CallRule(used: "read the open apps", flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.count <= 1, fit.rest.first?.isEmpty != true else { return nil }
            return Self.list(of: fit.rest.first, fit.form)
        },
        CommandVerb("quit", "<app>", rule: quitRule) { words in
            words.one.flatMap { $0.isEmpty || $0.hasPrefix("-") ? nil : Self.quit($0) }
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        CommandAnswer.work { [mac = context.mac.apps] in
            let apps = try Mac.part(mac, "apps")
            switch self {
            case .list(let id, let form):
                return try form.text(of: try await apps.list().filter { id == nil || $0.id == id })
            case .quit(let id):
                try await apps.quit(id)
                return ""
            }
        }
    }
}
