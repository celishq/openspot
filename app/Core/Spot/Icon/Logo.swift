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
        let sites = Self.all.flatMap { logo in logo.sites.map { (logo: logo, site: $0) } }
        guard let nearest = sites.filter({ Self.covers($0.site, host: host, path: path) }).max(by: { $0.site.count < $1.site.count }) else { return nil }
        self = nearest.logo
    }

    var text: String { Self.prefix + name }

    private static let byName = Dictionary(uniqueKeysWithValues: all.map { ($0.name, $0) })

    private static func covers(_ site: String, host: String, path: String) -> Bool {
        let parts = site.split(separator: "/", maxSplits: 1)
        guard host == parts[0] || host.hasSuffix("." + parts[0]) else { return false }
        return parts.count == 1 || path == "/\(parts[1])" || path.hasPrefix("/\(parts[1])/")
    }
}
