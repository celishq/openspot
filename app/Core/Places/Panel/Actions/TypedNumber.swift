import Foundation

struct TypedNumber {
    private static let form = try? NSRegularExpression(pattern: #"^(.*?)\s*(=?)\s*(?!-?[1-9]\d{0,2},\d{3}$)(-?(?:\d+(?:[.,]\d*)?|[.,]\d+))$"#)

    let words: String
    let isOfCode: Bool
    let value: String

    init?(_ query: String) {
        guard let match = Self.form?.firstMatch(in: query, range: NSRange(query.startIndex..., in: query)) else { return nil }
        let parts = (1...3).compactMap { Range(match.range(at: $0), in: query).map { String(query[$0]) } }
        guard parts.count == 3 else { return nil }
        words = parts[0]
        isOfCode = !parts[1].isEmpty
        value = parts[2].replacingOccurrences(of: ",", with: ".")
    }
}
