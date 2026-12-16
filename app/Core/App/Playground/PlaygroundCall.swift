import Foundation

public enum PlaygroundCall: NounCall {
    case open(String?)

    static let noun = CommandNoun("playground", verbs: [
        CommandVerb("open", "[<page>]", rule: CallRule(inShow: .changes("opens the Playground"))) { words in
            words.rest.count <= 1 ? Self.open(words.rest.first) : nil
        }
    ])
}
