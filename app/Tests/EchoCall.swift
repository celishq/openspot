import Foundation
@testable import OpenspotCore

enum EchoCall: NounCall {
    case bytes
    case terminal

    static let noun = CommandNoun("echo", group: .app, verbs: [
        CommandVerb("bytes", "", "Prints the bytes of stdin.", rule: CallRule(flags: .readsInput)) { $0.none ? Self.bytes : nil },
        CommandVerb("terminal", "", "Says whether stdout is a terminal.") { $0.none ? Self.terminal : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .bytes:
            { [input = context.inputBytes, output = context.output] in
                output.write(await input())
                return CommandAnswer()
            }
        case .terminal:
            { [output = context.output] in CommandAnswer(output: output.isTerminal ? "terminal\n" : "pipe\n") }
        }
    }
}
