import Foundation

struct SearchMeaning: Equatable, Sendable {
    private let words: [String]

    init(_ texts: [String]) {
        words = Array(Set(texts.flatMap(Self.words(in:))))
    }

    func share(of asked: [String]) -> Double {
        guard !asked.isEmpty else { return 0 }
        let found = asked.filter { ask in words.contains { Self.same($0, ask) } }
        return Double(found.count) / Double(asked.count)
    }

    static func words(in text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber }
            .map { stem(String($0)) }
            .filter { $0.count > 1 && !common.contains($0) }
    }

    private static func same(_ one: String, _ other: String) -> Bool {
        let (short, long) = one.count <= other.count ? (one, other) : (other, one)
        return short == long || short.count >= 3 && long.hasPrefix(short)
    }

    private static func stem(_ word: String) -> String {
        if word.count > 5, word.hasSuffix("ies") { return word.dropLast(3) + "y" }
        for ending in ["ing", "ed", "es", "s"] where word.count > ending.count + 3 && word.hasSuffix(ending) {
            return String(word.dropLast(ending.count))
        }
        return word
    }

    private static let common: Set<String> = [
        "a", "an", "and", "are", "as", "at", "be", "by", "can", "do", "for", "from", "how", "in", "into", "is", "it", "its", "me", "much",
        "my", "of", "on", "or", "out", "so", "that", "the", "their", "them", "then", "this", "to", "up", "what", "when", "which", "while",
        "with", "you", "your", "want", "need", "some", "one", "all", "each", "it's", "i", "about", "any", "get", "most", "spot"
    ]
}
