import Foundation

public enum SpotWords {
    public static let repoPath = "schema/words.json"

    public static var text: String {
        ManifestSchema.json(["uses": SpotUse.allCases.map(use), "renamed": SpotUse.deprecatedWords.mapValues(\.rawValue), "events": SpotEvent.all.map(event)])
    }

    private static func use(_ use: SpotUse) -> [String: Any] {
        let access = MacAccess.allCases.first(where: use.needs.contains)
        var words: [String: Any] = ["id": use.rawValue, "title": use.title, "deed": use.deed, "row": use.row.rawValue.lowercased(), "symbol": access?.symbol ?? use.symbol]
        words["tint"] = access.map { String(format: "#%06X", $0.tint) }
        return words
    }

    private static func event(_ event: SpotEvent) -> [String: Any] {
        var words: [String: Any] = ["name": event.name]
        words["words"] = event.words
        return words
    }
}
