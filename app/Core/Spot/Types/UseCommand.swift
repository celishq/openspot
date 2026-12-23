import Foundation

struct UseCommand: Sendable {
    let noun: String
    let method: String
    let words: [String]
    let slots: [CommandSlot]
    let use: SpotUse?

    private static let envNouns: Set<String> = [RunCall.noun.name, EmitCall.noun.name, CacheCall.noun.name]

    static func all(for uses: Set<SpotUse>, nouns: [CommandNoun] = CommandNoun.all, isBuiltIn: Bool = false) -> [UseCommand] {
        nouns.filter { !envNouns.contains($0.name) }.flatMap { noun in
            noun.shown.compactMap { verb -> UseCommand? in
                let name = ([noun.name] + verb.words).joined(separator: ".")
                let granted = verb.rules.filter { rule in rule.use.map { SpotUse.grants($0, to: uses, in: name) } != false }
                guard verb.rule.onlyPerson == nil || isBuiltIn, !granted.isEmpty else { return nil }
                return UseCommand(
                    noun: noun.name, method: verb.words.isEmpty ? "" : CommandSlot.identifier(verb.words), words: [noun.name] + verb.words,
                    slots: verb.slots, use: granted.lazy.compactMap(\.use).first
                )
            }
        }
    }

    static func spec(for uses: Set<SpotUse>, nouns: [CommandNoun], isBuiltIn: Bool) -> [String: [String: Any]] {
        var spec: [String: [String: Any]] = [:]
        for command in all(for: uses, nouns: nouns, isBuiltIn: isBuiltIn) {
            spec[command.noun, default: [:]][command.method] = ["words": command.words, "slots": command.slots.map(\.spec)]
        }
        return spec
    }
}
