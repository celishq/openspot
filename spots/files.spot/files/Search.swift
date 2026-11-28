import Foundation

/// The words typed in the sheet, folded to lower case, with the marks that Spotlight reads as its own taken out.
struct Search {
    let words: [String]
    private let whole: String

    init(_ text: String) {
        let folded = text.lowercased().filter { !"\"\\*".contains($0) }
        words = folded.split(whereSeparator: \.isWhitespace).map(String.init)
        whole = words.joined(separator: " ")
    }

    var isEmpty: Bool { words.isEmpty }

    /// How well a file name fits: nil when a word starts no word of the name, 3 for the whole name before its extension,
    /// 2 for a name that starts with the search, 1 for the rest, and 0 with no words.
    func rank(_ name: String) -> Int? {
        guard !words.isEmpty else { return 0 }
        let lower = name.lowercased()
        let spaced = " " + String(lower.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : " " })
        guard words.allSatisfy({ spaced.contains(" " + $0) }) else { return nil }
        let stem = lower.range(of: ".", options: .backwards).map { String(lower[..<$0.lowerBound]) } ?? lower
        if stem == whole { return 3 }
        return stem.hasPrefix(whole) ? 2 : 1
    }
}
