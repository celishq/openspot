import Foundation

struct TimeLength: Equatable, Sendable {
    private static let limit = 1e9

    let seconds: Int
    let countsSeconds: Bool

    init?(_ words: String) {
        var rest = Substring(Self.spelled(words.hasPrefix("in ") ? String(words.dropFirst(3)) : words))
        var total = 0.0
        var units: Set<Character> = []
        while !rest.isEmpty {
            guard let part = rest.prefixMatch(of: /(\d+(?:[.,]\d+)?)[ -]*(hours?|hrs?|h|minutes?|mins?|m|seconds?|secs?|s)(?!\p{L})(?:(?: and |, ?| )(?=\d))?/),
                  let count = Double(part.1.replacing(",", with: ".")) else { return nil }
            total += count * (part.2.hasPrefix("h") ? 3600 : part.2.hasPrefix("m") ? 60 : 1)
            units.formUnion(part.2.prefix(1))
            rest = rest[part.range.upperBound...]
        }
        guard !words.isEmpty, total < Self.limit else { return nil }
        seconds = Int(total.rounded())
        countsSeconds = units.contains("s")
    }

    private static func spelled(_ words: String) -> String {
        let whole = { (count: Substring) in Int(count) ?? 1 }
        return words
            .replacing(/^three quarters of an hour$/, with: "45m")
            .replacing(/^(?:a )?quarter (?:of an )?hour$/, with: "15m")
            .replacing(/^(\d+|an?) and a half (hour|minute)s?$/) { "\(whole($0.1)).5 \($0.2)s" }
            .replacing(/^(\d+|an?) (hour|minute)s? and a half$/) { "\(whole($0.1)).5 \($0.2)s" }
            .replacing(/^(?:a )?half (?:an? )?(hour|minute)$/) { "0.5 \($0.1)" }
            .replacing(/\ban? (?=(?:hour|hr|minute|min)\b)/, with: "1 ")
            .replacing(/^(\d+) ?(?:hours?|hrs?|h) ?(\d{1,2})$/) { "\($0.1)h \($0.2)m" }
    }
}
