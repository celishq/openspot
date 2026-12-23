import Foundation

struct UseCommand: Sendable {
    let noun: String
    let method: String
    let words: [String]
    let slots: [CommandSlot]
    let use: SpotUse?

    private static let envNouns: Set<String> = [RunCall.noun.name, EmitCall.noun.name, CacheCall.noun.name]

    static func all(for uses: Set<SpotUse>, nouns: [CommandNoun] = CommandNoun.all, isBuiltIn: Bool = false) -> [UseCommand] {
        let uses = uses.union(SpotUse.free).union(uses.contains(.record) ? [.screen] : [])
        return nouns.filter { !envNouns.contains($0.name) }.flatMap { noun in
            noun.shown.filter { ($0.rule.onlyPerson == nil || isBuiltIn) && $0.rules.contains { $0.use.map(uses.contains) != false } }.map { verb in
                UseCommand(
                    noun: noun.name, method: verb.words.isEmpty ? "" : CommandSlot.identifier(verb.words), words: [noun.name] + verb.words,
                    slots: verb.slots, use: verb.rules.compactMap(\.use).first(where: uses.contains)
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
