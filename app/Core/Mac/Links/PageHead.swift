import Foundation

public struct PageHead: Equatable, Sendable {
    public static let byteLimit = 512 << 10
    static let wordLimit = 300

    public var title: String?
    public var site: String?
    public var description: String?

    public init(title: String? = nil, site: String? = nil, description: String? = nil) {
        self.title = title
        self.site = site
        self.description = description
    }

    public init(html: String) {
        let head = html.firstRange(of: #/(?i)<\/head/#).map { html[..<$0.lowerBound] } ?? html[...]
        var metas: [String: String] = [:]
        for tag in head.matches(of: #/(?i)<meta\s(?:"[^"]*"|'[^']*'|[^'">])*>/#) {
            let attributes = Self.attributes(of: tag.output)
            guard let content = attributes["content"].flatMap(Self.words) else { continue }
            for name in [attributes["name"], attributes["property"]].compactMap({ $0?.lowercased() }) where metas[name] == nil { metas[name] = content }
        }
        title = head.firstMatch(of: #/(?is)<title[^>]*>(.*?)<\/title/#).flatMap { Self.words(String($0.output.1)) }
        site = metas["og:site_name"] ?? metas["application-name"]
        description = metas["description"] ?? metas["og:description"] ?? metas["twitter:description"]
    }

    func named(by url: URL?) -> PageHead {
        PageHead(title: title, site: url.flatMap(Logo.init(of:))?.title ?? site, description: description)
    }

    private static func attributes(of tag: Substring) -> [String: String] {
        var found: [String: String] = [:]
        for match in tag.matches(of: #/([a-zA-Z:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))/#) {
            let value = match.output.2 ?? match.output.3 ?? match.output.4 ?? ""
            let key = match.output.1.lowercased()
            if found[key] == nil { found[key] = String(value) }
        }
        return found
    }

    private static func words(_ text: String) -> String? {
        let line = decoded(text).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return line.isEmpty ? nil : String(line.prefix(wordLimit))
    }

    private static func decoded(_ text: String) -> String {
        text.replacing(#/&(#[xX][0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);/#) { match in
            let name = match.output.1
            guard name.hasPrefix("#") else { return entities[String(name)] ?? String(match.output.0) }
            let digits = name.dropFirst()
            let code = digits.lowercased().hasPrefix("x") ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
            return code.flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? String(match.output.0)
        }
    }

    private static let entities = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "ndash": "–", "mdash": "—", "hellip": "…",
        "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "middot": "·", "bull": "•", "copy": "©", "reg": "®", "trade": "™"
    ]
}
