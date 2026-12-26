import Foundation

enum PromptCall: NounCall {
    case new(String)
    case change(id: String, words: String, failure: String?)
    case theme(String, words: String)

    static let noun = CommandNoun("prompt", verbs: [
        CommandVerb("new", "<words>...") { words in
            Self.new(words.rest.joined(separator: " "))
        },
        CommandVerb("change", "<id> [--failure <text>] [words]...") { words in
            guard let fit = words.fit, let id = fit.rest.first else { return nil }
            return Self.change(id: id, words: fit.rest.dropFirst().joined(separator: " "), failure: fit.value("--failure"))
        },
        CommandVerb("theme", "<name> <words>...") { words in
            words.rest.first.map { Self.theme($0, words: words.rest.dropFirst().joined(separator: " ")) }
        }
    ])
}
