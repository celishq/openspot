import Foundation

public struct FrameFault: Equatable, Sendable {
    public let words: String
    public let line: Int?

    public static func faults(_ all: [String], in text: String) -> [FrameFault] {
        let lines = FrameSyntax.lines(in: text)
        let whole = text as NSString
        let word = { (range: NSRange?) in range.map { whole.substring(with: $0) } ?? "" }
        var blocks: [[FrameSyntax.Line]] = []
        for line in lines {
            if line.role == .head { blocks.append([line]) } else if line.role == .key, !blocks.isEmpty { blocks[blocks.count - 1].append(line) }
        }
        return all.map { words in
            if let line = Self.line(in: words) { return FrameFault(words: words, line: line) }
            let id = words.hasPrefix("the root") ? nil : named(in: words)
            guard let block = words.hasPrefix("the root") ? blocks.first : blocks.first(where: { word($0.first?.value) == id }) else {
                return FrameFault(words: words, line: nil)
            }
            let named = words.components(separatedBy: ": ").dropFirst().last.map { $0.trimmingCharacters(in: .whitespaces) }
            let marked = named.flatMap { named in
                block.first { word($0.key) == named } ?? block.first { word($0.value).split(separator: " ").contains { $0 == named } }
            }
            return FrameFault(words: words, line: (marked ?? block[0]).number)
        }
    }

    private static func line(in words: String) -> Int? {
        let parts = words.split(separator: " ", maxSplits: 2)
        return parts.count > 1 && parts[0] == "line" ? Int(parts[1]) : nil
    }

    private static func named(in words: String) -> String? {
        let parts = words.split(separator: " ").map(String.init)
        if let called = parts.firstIndex(of: "called"), called + 1 < parts.count { return clean(parts[called + 1]) }
        guard parts.count > 2, parts[0] == "the" else { return nil }
        return clean(parts[2])
    }

    private static func clean(_ word: String) -> String {
        word.trimmingCharacters(in: CharacterSet(charactersIn: ",.:"))
    }
}
