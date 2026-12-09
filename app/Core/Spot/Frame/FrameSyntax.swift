import Foundation

public enum FrameSyntax {
    public enum Role: Sendable {
        case head, key, blank, end
    }

    public struct Line: Equatable, Sendable {
        public let number: Int
        public let range: NSRange
        public let role: Role
        public let key: NSRange?
        public let value: NSRange?
    }

    public static func lines(in text: String) -> [Line] {
        let whole = text as NSString
        var lines: [Line] = []
        var start = 0
        var isFirst = true
        while start <= whole.length {
            let rest = NSRange(location: start, length: whole.length - start)
            let end = whole.range(of: "\n", range: rest).location
            let stop = end == NSNotFound ? whole.length : end
            let range = NSRange(location: start, length: stop - start - (stop > start && whole.character(at: stop - 1) == 13 ? 1 : 0))
            let words = whole.substring(with: range)
            let equal = (words as NSString).range(of: "=")
            let role: Role = words.trimmingCharacters(in: .whitespaces).isEmpty ? .blank : words == "---" ? .end : isFirst ? .head : .key
            let hasPair = (role == .head || role == .key) && equal.location != NSNotFound
            lines.append(Line(
                number: lines.count + 1,
                range: range,
                role: role,
                key: hasPair ? NSRange(location: start, length: equal.location) : nil,
                value: hasPair ? NSRange(location: start + equal.location + 1, length: range.length - equal.location - 1) : nil
            ))
            isFirst = role == .blank || role == .end
            guard end != NSNotFound else { break }
            start = end + 1
        }
        return lines
    }
}
