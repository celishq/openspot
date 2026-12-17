import Foundation

enum WindowCall: NounCall {
    case frame
    case move(WindowMove)
    case list(of: String?)

    static let noun = CommandNoun("window", verbs: [
        CommandVerb("frame", "", rule: CallRule(use: .windows, used: "read the place of a window", needs: [.accessibility])) { $0.none ? Self.frame : nil },
        CommandVerb("move", "frame...", rule: CallRule(use: .windows, used: "moved a window", inShow: .changes("moves a window"), needs: [.accessibility])) { words in
            words.none ? nil : WindowMove(words: words.rest).map(Self.move)
        },
        CommandVerb("list", "[bundle-id]", rule: CallRule(use: .windows, used: "read the open windows", flags: .needsApp, needs: [.accessibility])) { words in
            if words.none { return Self.list(of: nil) }
            return words.one.flatMap { $0.isEmpty || $0.hasPrefix("-") ? nil : Self.list(of: $0) }
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .frame: CommandAnswer.work { [mac = context.mac.windows] in try await Mac.part(mac, "windows").frame().text }
        case .move(let move): CommandAnswer.work { [mac = context.mac.windows] in
            try await Mac.part(mac, "windows").move(move)
            return ""
        }
        case .list(let app): CommandAnswer.work { [mac = context.mac.windows] in
            try await Mac.part(mac, "windows").list(of: app).map(\.block).joined()
        }
        }
    }
}
