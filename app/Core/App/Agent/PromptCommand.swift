import Foundation

enum PromptCommand: NounCommand {
    case new(String)
    case change(id: String, words: String, failure: String?)
    case theme(String, words: String)

    static let noun = CommandNoun("prompt", group: .build, verbs: [
        CommandVerb("new", "<words>...", "Prints a prompt that asks a coding agent to build a spot that does what the words say, to the end, with no question.") { words in
            Self.new(words.rest.joined(separator: " "))
        },
        CommandVerb("change", "<id> [--failure <text>] [words]...", "Prints a prompt that asks a coding agent to change the spot as the words say, with what the stats counted of it over 14 days. With no words, its goal follows those counts, or else a review of the spot.") { words in
            guard let fit = words.fit, let id = fit.rest.first else { return nil }
            return Self.change(id: id, words: fit.rest.dropFirst().joined(separator: " "), failure: fit.value("--failure"))
        },
        CommandVerb("theme", "<name> <words>...", "Prints a prompt that asks a coding agent to change a theme as the words say, to the end, with no question.") { words in
            words.rest.first.map { Self.theme($0, words: words.rest.dropFirst().joined(separator: " ")) }
        }
    ])
}
