import Foundation

public struct SearchAlias: Hashable, Identifiable, Sendable {
    public let word: String
    public let spot: String
    public let run: String?
    public let title: String

    static let section = "aliases"

    init(word: String, spot: String, run: String? = nil, title: String) {
        self.word = word
        self.spot = spot
        self.run = run
        self.title = title
    }

    public var id: String {
        word
    }

    var entry: String {
        run.map { "\(spot)\n\($0)" } ?? spot
    }

    static func word(_ text: String) -> String? {
        let word = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return SlashCommand.isWord(word[...]) ? word : nil
    }
}

extension SearchAlias {
    init?(key: String, value: ConfigDocument.Value?) {
        guard let word = Self.word(ofKey: key), case .table(let fields)? = value, case .string(let spot)? = fields["spot"] else { return nil }
        let run: String? = if case .string(let run)? = fields["run"] { run } else { nil }
        let title: String = if case .string(let title)? = fields["title"] { title } else { run ?? spot }
        self.init(word: word, spot: spot, run: run, title: title)
    }

    static func word(ofKey key: String) -> String? {
        word(key.trimmingCharacters(in: CharacterSet(charactersIn: "\"")))
    }

    var key: String {
        word.allSatisfy { $0.isASCII && $0 != "." } ? word : "\"\(word)\""
    }

    var value: ConfigDocument.Value {
        .table(["spot": .string(spot), "title": .string(title)].merging(run.map { ["run": .string($0)] } ?? [:]) { first, _ in first })
    }
}
