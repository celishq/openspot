import Foundation

public struct HintWords: Hashable, Sendable {
    public struct Group: Hashable, Sendable {
        public let key: String?
        public let words: String
    }

    private static let keySymbols = CharacterSet(charactersIn: "⌘⌥⌃⇧⏎↩⌫⎋⇥↑↓←→")
    private static let keyNames: Set<String> = ["Esc", "Tab", "Space", "Return", "Delete"]

    public let groups: [Group]
    public let due: Date?

    public init(_ text: String, due: Date? = nil, lead: [String] = []) {
        self.due = due
        groups = lead.map { Group(key: nil, words: $0) } + text.components(separatedBy: "  ").compactMap { group in
            let words = group.split(separator: " ").map(String.init)
            guard let first = words.first else { return nil }
            let rest = words.dropFirst().joined(separator: " ")
            guard Self.isKey(first, hasWords: !rest.isEmpty) else { return Group(key: nil, words: words.joined(separator: " ")) }
            return Group(key: first, words: rest)
        }
    }

    public static func timeLeft(until due: Date, at now: Date) -> String {
        let minutes = max(1, Int((due.timeIntervalSince(now) / 60).rounded(.up)))
        return minutes > 60 ? "\(Int((Double(minutes) / 60).rounded(.up))) h left" : "\(minutes) min left"
    }

    private static func isKey(_ word: String, hasWords: Bool) -> Bool {
        if word.unicodeScalars.contains(where: keySymbols.contains) || keyNames.contains(word) { return true }
        return hasWords && word.count == 1 && word.first?.isUppercase == true
    }
}
