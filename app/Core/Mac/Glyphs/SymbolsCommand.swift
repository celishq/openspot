import Foundation

enum SymbolsCommand: NounCommand {
    case rows

    static let noun = CommandNoun("symbols", group: .mac, verbs: [
        CommandVerb("list", "", "Prints each symbol of the Character Viewer as a row, with its name and section.", rule: CallRule(flags: .pure)) { $0.none ? Self.rows : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        CommandAnswer.work { try SymbolCatalog().rows() }
    }
}
