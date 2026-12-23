import Foundation

extension Spot {
    var pictureReach: PictureReach {
        let isOfApp = self.isBuiltIn || self.host != nil
        let isSent = self.remoteSpot != nil || self.isCore && self.takesChannels
        if isOfApp || isSent || self.uses.contains(.fullAccess) { return .anySite }
        guard self.uses.contains(.network) else { return .sites([]) }
        return self.listed[.network].map { .sites($0.keys.sorted()) } ?? .anySite
    }

    func iconRefusal(_ icon: String?) -> String? {
        guard let icon, self.pictureReach.admits(icon) == nil else { return nil }
        return "\(self.name) can't set an icon from the web, since its [uses.network] doesn't name the site."
    }
}
