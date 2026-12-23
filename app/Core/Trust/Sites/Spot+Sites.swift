import Foundation

extension Spot {
    static let siteUses: Set<SpotUse> = [.network, .open]

    func sites(of use: SpotUse) -> SiteReach {
        guard self.uses.contains(use) else { return .nowhere }
        return self.listed[use].map { .sites(Set($0.keys)) } ?? .anySite
    }

    var unlimitedUses: Set<SpotUse> {
        unlimitedUses(in: [:])
    }

    func unlimitedUses(in settings: [String: [String: String]]) -> Set<SpotUse> {
        self.uses.filter { !Self.siteUses.contains($0) || sites(of: $0) == .anySite }.union(opensFreely(in: settings) ? [.open] : [])
    }

    func opensFreely(in settings: [String: [String: String]] = [:]) -> Bool {
        self.listed[.open] == nil && !SpotReach(spot: self).reads && (writes(in: settings) ?? []).isEmpty
    }

    var handsClipboard: Bool {
        self.uses.contains(.clipboardRead) && !self.ownUses.contains(.clipboardRead) && self.actionUses.values.contains { $0.contains(.clipboardRead) }
    }

    var clipboardPress: String {
        let titles = self.actions.filter { self.actionUses[$0.id]?.contains(.clipboardRead) == true }.compactMap(\.title)
        return titles.isEmpty ? "the button for it" : titles.joined(separator: " or ")
    }

    func grants(_ call: SpotUseCall) -> Bool {
        if SpotUse.free.contains(call.use) || self.uses.contains(call.use) { return true }
        return switch call.use {
        case .open: opensFreely()
        case .screen: self.uses.contains(.record)
        case .apps: call.name == "browser.close" && self.uses.contains(.open)
        default: false
        }
    }

    func clipboardRefusal(_ request: SpotCaller.Request?) -> String? {
        guard handsClipboard else { return nil }
        if let request, request.isByPerson, request.chain.isEmpty, self.actionUses[request.handler]?.contains(.clipboardRead) == true { return nil }
        return "\(self.name) gets your clipboard only when you press \(clipboardPress)."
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
        let sites = sites(of: .open)
        guard self.uses.contains(.open), sites != .anySite else { return nil }
        let url = URL(string: address)
        let isPlain = !address.contains { $0 == "\\" || $0.isWhitespace } && url?.user() == nil && ["http", "https"].contains(url?.scheme?.lowercased() ?? "")
        if isPlain, let host = url?.host(), sites.allows(host) { return nil }
        return "Openspot keeps \(self.name) from opening \(address). Add its site to [uses.open] in its spot.toml."
    }

    func iconRefusal(_ icon: String?) -> String? {
        guard let icon, pictureSites.admits(icon) == nil else { return nil }
        return "\(self.name) can't set an icon from the web, since its [uses.network] doesn't name the site."
    }
}
