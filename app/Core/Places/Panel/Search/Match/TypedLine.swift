import Foundation

struct TypedLine {
    let first: String
    let rest: String
    private let line: String
    private let words: [Substring]

    init?(_ text: String) {
        line = text
        words = text.split(whereSeparator: \.isWhitespace)
        guard words.count > 1 else { return nil }
        first = String(words[0])
        rest = String(text[words[1].startIndex...])
    }

    func text(after title: String) -> String? {
        let name = title.split { !$0.isLetter && !$0.isNumber }
        let count = zip(words, name).prefix { Self.isSame($0, $1) }.count
        guard count > 0, count < words.count else { return nil }
        return String(line[words[count].startIndex...])
    }

    private static func isSame(_ word: Substring, _ other: Substring) -> Bool {
        word.map(FoldedText.code) == other.map(FoldedText.code)
    }
}
