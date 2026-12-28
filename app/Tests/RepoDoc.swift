import Foundation

struct RepoDoc {
    struct Fence {
        let language: String
        let text: String
    }


    let path: String
    let text: String

    init(_ path: String) throws {
        self.path = path
        text = try String(contentsOf: Repo.root.appendingPathComponent(path), encoding: .utf8)
    }

    static func all() throws -> [RepoDoc] {
        try ["AGENTS.md", "CLAUDE.md", "CONTRIBUTING.md", "GLOSSARY.md", "SPOTS.md", "README.md", "TRUST.md", "MANUAL.md", "core/AGENTS.md"]
            .map(RepoDoc.init) + pages() + pages(of: "MANUAL.md") + drafts()
    }

    static func drafts() throws -> [RepoDoc] {
        let walk = FileManager.default.enumerator(atPath: Repo.root.appendingPathComponent("docs").path)
        return try (walk?.compactMap { $0 as? String } ?? []).filter { $0.hasSuffix(".md") }.sorted().map { try RepoDoc("docs/" + $0) }.filter(\.isDraft)
    }

    var isDraft: Bool {
        text.hasPrefix("---\n") && text.contains("\ndraft: true\n")
    }

    static func pages(of map: String = "SPOTS.md") throws -> [RepoDoc] {
        var paths: [String] = []
        for path in matches(#"\]\((docs/[^)#]+\.md)\)"#, in: try RepoDoc(map).text).map({ $0[1] }) where !paths.contains(path) {
            paths.append(path)
        }
        return try paths.map(RepoDoc.init)
    }

    var folder: URL {
        Repo.root.appendingPathComponent(path).deletingLastPathComponent()
    }

    var prose: String {
        var kept: [String] = []
        var inFence = false
        for line in text.components(separatedBy: "\n") {
            if line.hasPrefix("```") { inFence.toggle(); continue }
            if !inFence { kept.append(line) }
        }
        return kept.joined(separator: "\n")
    }

    var fences: [Fence] {
        var found: [Fence] = []
        var language: String?
        var lines: [String] = []
        for line in text.components(separatedBy: "\n") {
            if let open = language {
                if line == "```" {
                    found.append(Fence(language: open, text: lines.map { $0 + "\n" }.joined()))
                    language = nil
                } else {
                    lines.append(line)
                }
            } else if line.hasPrefix("```") {
                language = String(line.dropFirst(3))
                lines = []
            }
        }
        return found
    }

    var headings: [String] {
        prose.components(separatedBy: "\n").filter { $0.hasPrefix("#") && $0.contains("# ") }.map { String($0.drop { $0 == "#" }.dropFirst()) }
    }

    var anchors: Set<String> {
        Set(headings.map(Self.anchor)).union(Self.matches(#"<a id="([^"]+)"></a>"#, in: prose).map { $0[1] })
    }

    static func anchor(of heading: String) -> String {
        heading.lowercased().filter { $0.isLetter || $0.isNumber || $0 == " " || $0 == "-" || $0 == "_" }.replacingOccurrences(of: " ", with: "-")
    }

    static func matches(_ pattern: String, in text: String) -> [[String]] {
        let expression = try! NSRegularExpression(pattern: pattern)
        let whole = text as NSString
        return expression.matches(in: text, range: NSRange(location: 0, length: whole.length)).map { match in
            (0..<match.numberOfRanges).map { match.range(at: $0).location == NSNotFound ? "" : whole.substring(with: match.range(at: $0)) }
        }
    }
}
