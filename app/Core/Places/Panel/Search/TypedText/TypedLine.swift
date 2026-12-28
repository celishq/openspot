import Foundation

struct TypedLine {
    let first: String
    let rest: String
    private let line: String
    private let words: [(start: String.Index, letters: [UInt32])]

    init?(_ text: String) {
        line = text
        words = Self.words(of: text)
        let parts = text.split(maxSplits: 1, whereSeparator: \.isWhitespace)
        guard parts.count > 1 else { return nil }
        first = String(parts[0])
        rest = parts[1].trimmingCharacters(in: .whitespaces)
    }

    func text(after name: [[UInt32]]) -> String? {
        let count = zip(words, name).prefix { $0.letters == $1 }.count
        guard count > 0, count < words.count else { return nil }
        let isWholeName = words.allSatisfy { word in name.contains { $0.starts(with: word.letters) } }
        return isWholeName ? nil : String(line[words[count].start...])
    }

    static func words(of text: String) -> [(start: String.Index, letters: [UInt32])] {
        text.split(whereSeparator: \.isWhitespace).compactMap { word in
            let isMark = { (character: Character) in !character.isLetter && !character.isNumber }
            guard let last = word.lastIndex(where: { !isMark($0) }), let first = word.firstIndex(where: { !isMark($0) }) else { return nil }
            return (word.startIndex, word[first...last].map(FoldedText.code))
        }
    }
}
