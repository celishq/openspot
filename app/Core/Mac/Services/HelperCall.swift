import Foundation

public enum HelperCall: NounCall {
    case capability(String)
    case labels(String)
    case lift(String, to: String)
    case glyphs(side: Double, fontSize: Double, path: String)

    static let noun = CommandNoun("helper", isListed: false, verbs: [
        CommandVerb("", rule: CallRule(flags: .ownProcess)) { words in words.one.map(Self.capability) },
        CommandVerb("labels", rule: CallRule(flags: .ownProcess)) { words in words.one.map(Self.labels) },
        CommandVerb("lift", rule: CallRule(flags: .ownProcess)) { words in
            words.rest.count == 2 ? Self.lift(words.rest[0], to: words.rest[1]) : nil
        },
        CommandVerb("glyphs", rule: CallRule(flags: .ownProcess)) { words in
            guard words.rest.count == 3, let side = Double(words.rest[0]), let fontSize = Double(words.rest[1]) else { return nil }
            return Self.glyphs(side: side, fontSize: fontSize, path: words.rest[2])
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        nil
    }
}
