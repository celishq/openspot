import Foundation

struct ChannelRefusal: LocalizedError, Equatable {
    private static let ends = [
        "answered": "The message has its answer already.",
        "gone": "The server no longer has the message, so its sender may not have your answer.",
        "changed": "The message changed since, so its answer is out of date.",
        "removed": "Its sender took the message back.",
        "timeout": "The message's time ran out."
    ]

    let words: String

    init(_ words: String) {
        self.words = words
    }

    var errorDescription: String? {
        let end = words.split(separator: ":").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        return Self.ends[end] ?? "The server refused it: \(words)"
    }
}
