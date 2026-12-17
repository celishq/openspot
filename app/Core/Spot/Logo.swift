import Foundation

public struct Logo: Hashable, Sendable {
    static let prefix = "logo:"

    public let name: String
    public let title: String
    public let ground: UInt32
    let sites: [String]

    init(_ name: String, _ title: String, ground: UInt32 = 0xFFFFFF, sites: [String]) {
        self.name = name
        self.title = title
        self.ground = ground
        self.sites = sites
    }

    public init?(name: String) {
        guard let logo = Self.byName[name] else { return nil }
        self = logo
    }

    init?(of url: URL) {
        guard let host = url.host()?.lowercased() else { return nil }
        let path = url.path()
        let fits = Self.all.flatMap { logo in logo.sites.filter { Self.holds($0, host: host, path: path) }.map { (logo, $0) } }
        guard let best = fits.max(by: { Self.weight(of: $0.1) < Self.weight(of: $1.1) }) else { return nil }
        self = best.0
    }

    var text: String { Self.prefix + name }

    private static let byName = Dictionary(uniqueKeysWithValues: all.map { ($0.name, $0) })

    private static func holds(_ site: String, host: String, path: String) -> Bool {
        let parts = site.split(separator: "/", maxSplits: 1)
        let name = String(parts[0])
        let isHost = name.hasPrefix("*.") ? host == name.dropFirst(2) || host.hasSuffix(name.dropFirst()) : host == name || host == "www.\(name)"
        guard isHost, parts.count == 2 else { return isHost }
        return path == "/\(parts[1])" || path.hasPrefix("/\(parts[1])/")
    }

    private static func weight(of site: String) -> Int {
        site.hasPrefix("*.") ? site.count : site.count + 1000
    }
}
