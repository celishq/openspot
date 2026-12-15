import Foundation

enum WindowCall: NounCall {
    case frame
    case move(WindowMove)

    static let noun = CommandNoun("window", verbs: [
        CommandVerb("frame", "", rule: CallRule(use: .windows, used: "read the place of a window", needs: [.accessibility])) { $0.none ? Self.frame : nil },
        CommandVerb("move", "frame...", rule: CallRule(use: .windows, used: "moved a window", inShow: .changes("moves a window"), needs: [.accessibility])) { words in
            words.none ? nil : WindowMove(words: words.rest).map(Self.move)
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .frame: CommandAnswer.work { [mac = context.mac.windows] in try await Mac.part(mac, "windows").frame().text }
        case .move(let move): CommandAnswer.work { [mac = context.mac.windows] in
            try await Mac.part(mac, "windows").move(move)
            return ""
        }
        }
    }
}
