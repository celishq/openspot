import Foundation

public struct Readme: Equatable, Sendable {
    public static let name = "readme.md"
    static let fileExtension = "md"

    public let text: String
    public let blocks: [MarkdownBlock]
    let folder: URL

    public init(_ text: String, in folder: URL) {
        self.text = text
        self.folder = folder
        blocks = MarkdownBlock.blocks(of: text, in: folder)
    }

    public static func url(beside file: URL) -> URL {
        file.deletingLastPathComponent().appendingPathComponent(name)
    }

    static func read(at url: URL) -> String {
        (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    public func blocks(under title: String) -> [MarkdownBlock] {
        guard case .text(let paragraphs)? = blocks.first, let first = paragraphs.first, first.level == 1, String(first.text.characters) == title else { return blocks }
        let rest = Array(paragraphs.dropFirst())
        return (rest.isEmpty ? [] : [.text(rest)]) + blocks.dropFirst()
    }

    var lines: [String] {
        guard !text.isEmpty else { return [] }
        let full = text.replacing(#/!\[([^\]]*)\]\(([^)\s]+)\)/#) { match in
            let source = String(match.2)
            guard !source.hasPrefix("/"), !WebPictures.isWeb(source) else { return String(match.0) }
            return "![\(match.1)](\(folder.appendingPathComponent(source).path))"
        }
        return full.split(separator: "\n", omittingEmptySubsequences: false).dropLast(full.hasSuffix("\n") ? 1 : 0).map(String.init)
    }

    static func review(_ text: String) -> String {
        text.replacing(#/!\[([^\]]*)\]\(([^)\s]+)\)/#) { match in
            "[\(match.1.isEmpty ? URL(fileURLWithPath: String(match.2)).lastPathComponent : String(match.1))]"
        }
    }
}
