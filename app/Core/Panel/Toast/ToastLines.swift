import Foundation

public struct ToastLines: Equatable, Sendable {
    public let title: String
    public let detail: String

    init(_ words: String, detail: String?) {
        if let detail {
            title = words
            self.detail = detail
        } else {
            (title, self.detail) = Self.split(words)
        }
    }

    private init(title: String, detail: String) {
        self.title = title
        self.detail = detail
    }

    func adding(_ sentence: String?) -> ToastLines {
        guard let sentence else { return self }
        return ToastLines(title: title, detail: detail.isEmpty ? sentence : "\(detail) \(sentence)")
    }

    private static func split(_ words: String) -> (title: String, detail: String) {
        var isInKey = false
        var index = words.startIndex
        while index < words.endIndex {
            let character = words[index]
            let next = words.index(after: index)
            if character == "`" { isInKey.toggle() }
            if !isInKey, character == "\n" || ".!?".contains(character) && next < words.endIndex && words[next] == " " {
                let end = character == "\n" ? index : next
                return (String(words[..<end]), words[next...].trimmingCharacters(in: .whitespacesAndNewlines))
            }
            index = next
        }
        return (words, "")
    }
}
