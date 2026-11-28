import Foundation

/// What the person typed in the sheet, as its terms: each a word, a word with `*` or `?` inside, or a quoted phrase of
/// words in their order. A word or a phrase fits from the start of a word of a name, and a word with `*` or `?` fits
/// whole words. Each term is folded, with no case or accents, and any mark that is not a letter, a digit, `*` or `?`
/// is a space between words.
///
/// `from:<app>` outside quotes keeps the files that an app saved, such as `from:telegram`, and `from:airdrop` those that
/// AirDrop took in.
struct Search {
    let terms: [String]
    let from: String?
    private let whole: String
    private let patterns: [NSRegularExpression]

    init(_ text: String) {
        var terms: [String] = []
        var from: String?
        for (index, part) in text.components(separatedBy: "\"").enumerated() {
            let quoted = index % 2 == 1
            var pieces = quoted ? [part] : part.split(whereSeparator: \.isWhitespace).map(String.init)
            if !quoted {
                pieces = pieces.filter { piece in
                    guard piece.lowercased().hasPrefix("from:") else { return true }
                    from = Self.folded(String(piece.dropFirst(5)), keeping: "")
                    return false
                }
            }
            terms += pieces.map { Self.folded($0, keeping: "*?") }.filter { !$0.isEmpty }
        }
        self.terms = terms
        self.from = from?.isEmpty == false ? from : nil
        whole = terms.joined(separator: " ")
        patterns = terms.compactMap { term in
            let parts = term.map { $0 == "*" ? ".*" : $0 == "?" ? "." : NSRegularExpression.escapedPattern(for: String($0)) }
            let end = term.contains(where: { "*?".contains($0) }) ? "(?= |$)" : ""
            return try? NSRegularExpression(pattern: " " + parts.joined() + end)
        }
    }

    var isEmpty: Bool { terms.isEmpty }

    /// The terms as Spotlight takes them, which knows `*` and no `?`.
    var spotlightTerms: [String] {
        terms.map { $0.replacingOccurrences(of: "?", with: "*") }
    }

    /// How well a file name fits: nil when a term starts no word of the name, 3 for the whole name before its extension,
    /// 2 for a name that starts with the search, 1 for the rest, and 0 with no terms.
    func rank(_ name: String) -> Int? {
        guard !terms.isEmpty else { return 0 }
        let spaced = " " + Self.folded(name, keeping: "")
        let range = NSRange(spaced.startIndex..., in: spaced)
        guard patterns.allSatisfy({ $0.firstMatch(in: spaced, range: range) != nil }) else { return nil }
        let stem = Self.folded((name as NSString).deletingPathExtension, keeping: "")
        if stem == whole { return 3 }
        return stem.hasPrefix(whole) ? 2 : 1
    }

    /// Whether the app that saved a file is the one of `from:`, by a part of its name, and AirDrop by its own word.
    func fits(source: String?) -> Bool {
        guard let from else { return true }
        guard let source else { return false }
        let app = Self.folded(source, keeping: "")
        return app.contains(from) || from == "airdrop" && app == "sharingd"
    }

    private static func folded(_ text: String, keeping kept: String) -> String {
        let plain = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
        let spaced = String(plain.map { $0.isLetter || $0.isNumber || kept.contains($0) ? $0 : " " })
        return spaced.split(separator: " ").joined(separator: " ")
    }
}
