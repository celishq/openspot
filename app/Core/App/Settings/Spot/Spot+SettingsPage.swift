import Foundation

extension Spot {
    var hasSettingsPage: Bool {
        !isOfApp || !self.settings.isEmpty
    }

    var isListedInHub: Bool {
        !isOfApp || hasSettingsPage && !self.editsSpots
    }

    var isOfApp: Bool {
        self.id.hasPrefix(ReservedSetting.appSpot + "/")
    }
}
