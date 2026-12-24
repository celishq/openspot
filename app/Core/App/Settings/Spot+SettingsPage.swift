import Foundation

extension Spot {
    var hasSettingsPage: Bool {
        !isOfApp || !self.settings.isEmpty
    }

    var isPageOfSettings: Bool {
        isOfApp && hasSettingsPage && !self.editsSpots
    }

    private var isOfApp: Bool {
        self.id.hasPrefix(ReservedSetting.appSpot + "/")
    }
}
