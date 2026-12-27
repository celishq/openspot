import Foundation

enum SchemaCall: NounCall {
    case print, words

    static let noun = CommandNoun("schema", verbs: [
        CommandVerb("", "") { $0.none ? Self.print : nil },
        CommandVerb("words", "") { $0.none ? Self.words : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .print: { CommandAnswer(output: ManifestSchema.text) }
        case .words: { CommandAnswer(output: SpotWords.text) }
        }
    }
}
