import Foundation

extension Spot {
    static let siteUses: Set<SpotUse> = [.network, .browser]

    func sites(of use: SpotUse) -> SiteReach {
        guard self.uses.contains(use) else { return .nowhere }
        return self.listed[use].map { .sites(Set($0.keys)) } ?? .anySite
    }

    var unlimitedUses: Set<SpotUse> {
        self.uses.filter { !Self.siteUses.contains($0) || sites(of: $0) == .anySite }
    }

    var pictureSites: SiteReach {
        let isOfApp = self.isBuiltIn || self.host != nil
        if isOfApp || self.remoteSpot != nil || isChannelInbox || self.uses.contains(.fullAccess) { return .anySite }
        return sites(of: .network)
    }

    func siteRefusal(_ host: String) -> String? {
        guard self.uses.contains(.network), !sites(of: .network).allows(host) else { return nil }
        return "Openspot keeps \(self.name) from reaching \(host). Add it to [uses.network] in its spot.toml."
    }

    func pageRefusal(_ address: String) -> String? {
        let sites = sites(of: .browser)
        guard self.uses.contains(.browser), sites != .anySite else { return nil }
        let url = URL(string: address)
        let isPlain = !address.contains { $0 == "\\" || $0.isWhitespace } && url?.user() == nil && ["http", "https"].contains(url?.scheme?.lowercased() ?? "")
        if isPlain, let host = url?.host(), sites.allows(host) { return nil }
        return "Openspot keeps \(self.name) from opening \(address). Add its site to [uses.browser] in its spot.toml."
    }

    func iconRefusal(_ icon: String?) -> String? {
        guard let icon, pictureSites.admits(icon) == nil else { return nil }
        return "\(self.name) can't set an icon from the web, since its [uses.network] doesn't name the site."
    }
}
