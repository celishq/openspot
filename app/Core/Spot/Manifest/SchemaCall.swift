import Foundation

enum SchemaCall: NounCall {
    case print

    static let noun = CommandNoun("schema", verbs: [
        CommandVerb("", "") { $0.none ? Self.print : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        { CommandAnswer(output: ManifestSchema.text) }
    }
}
