import Foundation

public struct SlashCommand: Equatable, Sendable {
    public let word: String
    public let text: String
    public let lead: String
    public let tail: String

    public init?(_ query: String) {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard let found = words.first(where: Self.isCommand) ?? (words.last == "/" ? words.last : nil) else { return nil }
        word = String(found.dropFirst())
        lead = String(query[..<found.startIndex])
        tail = String(query[found.endIndex...])
        let before = query[..<found.startIndex].trimmingCharacters(in: .whitespaces)
        let after = query[found.endIndex...].trimmingCharacters(in: .whitespaces)
        text = [before, after].filter { !$0.isEmpty }.joined(separator: " ")
    }

    private static func isCommand(_ word: Substring) -> Bool {
        word.first == "/" && isWord(word.dropFirst())
    }

    static func isWord(_ word: Substring) -> Bool {
        word.first?.isLetter == true && word.allSatisfy { $0.isLetter || $0.isNumber || "-_.".contains($0) }
    }
}
