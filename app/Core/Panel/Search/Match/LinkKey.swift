import Foundation

struct LinkKey: Hashable, Sendable {
    private static let tracking: Set<Substring> = ["gclid", "gbraid", "wbraid", "fbclid", "yclid", "msclkid", "mc_cid", "mc_eid", "_ga", "_gl", "srsltid"]

    private let text: String

    init?(_ text: String) {
        guard let link = Clipboard.link(in: text), let start = link.range(of: "://")?.upperBound else { return nil }
        let rest = link[start...]
        let hostEnd = rest.firstIndex { "/?#".contains($0) } ?? rest.endIndex
        let host = rest[..<hostEnd].lowercased()
        guard !host.isEmpty else { return nil }
        let anchorStart = rest.firstIndex(of: "#") ?? rest.endIndex
        let parts = rest[hostEnd..<anchorStart].split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        var path = parts.first ?? ""
        while path.last == "/" { path.removeLast() }
        let choices = parts.count > 1 ? parts[1].split(separator: "&").filter { !Self.isTracking($0) } : []
        let query = choices.isEmpty ? "" : "?" + choices.joined(separator: "&")
        self.text = (host.hasPrefix("www.") ? String(host.dropFirst(4)) : host) + path + query + rest[anchorStart...]
    }

    private static func isTracking(_ pair: Substring) -> Bool {
        let name = pair.prefix { $0 != "=" }
        return name.hasPrefix("utm_") || name.hasPrefix("gad_") || tracking.contains(name)
    }
}
