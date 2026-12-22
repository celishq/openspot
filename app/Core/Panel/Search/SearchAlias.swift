import Foundation

public struct SearchAlias: Hashable, Sendable {
    public let word: String
    public let row: SearchRow

    static let section = "aliases"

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
        self.init(word: word, row: SearchRow(spot: spot, run: run, title: title))
    }

    static func word(ofKey key: String) -> String? {
        word(key.trimmingCharacters(in: CharacterSet(charactersIn: "\"")))
    }

    var key: String {
        word.allSatisfy { $0.isASCII && $0 != "." } ? word : "\"\(word)\""
    }

    var value: ConfigDocument.Value {
        .table(["spot": .string(row.spot), "title": .string(row.title)].merging(row.run.map { ["run": .string($0)] } ?? [:]) { first, _ in first })
    }
}
