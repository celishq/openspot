import Foundation

enum BatchCall: NounCall {
    case run

    static let noun = CommandNoun("batch", verbs: [
        CommandVerb("", "", rule: CallRule(flags: [.readsInput, .needsApp])) { $0.none ? Self.run : nil }
    ])
}
