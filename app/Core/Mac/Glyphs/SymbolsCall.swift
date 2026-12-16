import Foundation

enum SymbolsCall: NounCall {
    case rows

    static let noun = CommandNoun("symbols", verbs: [
        CommandVerb("list", "", rule: CallRule(flags: .pure)) { $0.none ? Self.rows : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        CommandAnswer.work { try SymbolCatalog().rows() }
    }
}
