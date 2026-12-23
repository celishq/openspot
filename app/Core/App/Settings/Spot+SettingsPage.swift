import Foundation

extension Spot {
    var hasSettingsPage: Bool {
        !self.id.hasPrefix(ReservedSetting.appSpot + "/") || !self.settings.isEmpty
    }
}
