import Foundation

enum WindowCall: NounCall {
    case frame
    case move(WindowMove)
    case list(of: String?, PrintForm)

    static let noun = CommandNoun("window", verbs: [
        CommandVerb("frame", "", rule: CallRule(use: .windows, used: "read the place of a window", needs: [.accessibility])) { $0.none ? Self.frame : nil },
        CommandVerb("move", "frame...", rule: CallRule(use: .windows, used: "moved a window", inShow: .changes("moves a window"), needs: [.accessibility])) { words in
            words.none ? nil : WindowMove(words: words.rest).map(Self.move)
        },
        CommandVerb("list", "[--json] [app]", rule: CallRule(use: .windows, used: "read the open windows", flags: .needsApp, needs: [.accessibility])) { words in
            guard let fit = words.fit, fit.rest.count <= 1, fit.rest.first?.isEmpty != true else { return nil }
            return Self.list(of: fit.rest.first, fit.form)
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .frame: CommandAnswer.work { [mac = context.mac.windows] in try await Mac.part(mac, "windows").frame().text }
        case .move(let move): CommandAnswer.work { [mac = context.mac.windows] in
            try await Mac.part(mac, "windows").move(move)
            return ""
        }
        case .list(let app, let form): CommandAnswer.work { [mac = context.mac.windows] in
            try form.text(of: try await Mac.part(mac, "windows").list(of: app))
        }
        }
    }
}
