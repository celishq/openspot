import Foundation

struct ThingFacts: Equatable, Sendable {
    static let audioSymbol = "waveform"

    let title: String
    let caption: String
    let picture: String?

    init(_ value: Subject) {
        switch value.payload {
        case .url(let url):
            title = value.title ?? url
            caption = URL(string: url)?.host() ?? url
            picture = nil
        case .text(let words):
            let line = words.split(whereSeparator: \.isNewline).first.map(String.init) ?? words
            let count = words.split(whereSeparator: \.isWhitespace).count
            title = line
            caption = value.type == .color ? "Colour" : count == 1 ? "1 word" : "\(count) words"
            picture = value.type == .color ? line : nil
        case .files(let files):
            let paths = files.paths
            let folder = (((paths.first ?? "") as NSString).deletingLastPathComponent as NSString).lastPathComponent
            guard paths.count == 1, let path = paths.first else {
                title = "\(paths.count) files"
                caption = folder
                picture = nil
                return
            }
            let name = value.copy == nil ? (path as NSString).lastPathComponent : value.title ?? (path as NSString).lastPathComponent
            let ending = (path as NSString).pathExtension.uppercased()
            let kind = value.type == .folder ? "Folder" : ending.isEmpty ? "File" : ending
            title = Self.middle(name, keeping: SpotTokens.menuHeadCharacters)
            caption = value.copy == nil ? "\(folder) · \(kind)" : kind
            picture = Self.picture(of: value)
        }
    }

    static func middle(_ text: String, keeping limit: Int) -> String {
        guard text.count > limit, limit > 1 else { return text }
        let tail = (limit - 1) / 2
        return String(text.prefix(limit - 1 - tail)) + "…" + String(text.suffix(tail))
    }

    private static func picture(of value: Subject) -> String? {
        if let thumbnail = value.copy?.thumbnail { return thumbnail.path }
        guard case .files(let files) = value.payload, let path = files.paths.first, value.copy == nil else { return nil }
        return Subject.ContentType(ofPath: path) == .audio ? audioSymbol : path
    }
}
