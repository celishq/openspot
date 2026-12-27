import Foundation

enum TranslateCall: NounCall {
    case text(from: String?, to: String?)
    case languages

    static let noun = CommandNoun("translate", verbs: [
        CommandVerb("text", "[--from <code>] [--to <code>]", rule: CallRule(flags: .readsInput)) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.text(from: fit.value("--from").flatMap { $0 == "auto" ? nil : $0 }, to: fit.value("--to"))
        },
        CommandVerb("languages", "") { $0.none ? Self.languages : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .text(let from, let to): CommandAnswer.work { [mac = context.mac.translation, stdin = context.stdin] in
            guard let mac else { throw SpotError.fault(TranslatedText.needsNewerMac) }
            return try await mac.translate(await stdin.text(), from: from, to: to).block.text
        }
        case .languages: CommandAnswer.work { [mac = context.mac.translation] in
            guard let mac else { throw SpotError.fault(TranslatedText.needsNewerMac) }
            return TranslatedText.languages(try await mac.languages())
        }
        }
    }
}
