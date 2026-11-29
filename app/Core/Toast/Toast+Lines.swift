import Foundation

extension Toast {
    static func lines(of note: ToastNote, adding sentence: String?) -> (words: String, title: String, detail: String) {
        let words = [note.words, sentence].compactMap { $0 }.joined(separator: " ")
        guard let detail = note.detail else {
            let (title, rest) = split(words)
            return (words, title, rest)
        }
        return (words, note.words, [detail, sentence].compactMap { $0 }.joined(separator: " "))
    }

    static func split(_ words: String) -> (title: String, rest: String) {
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
