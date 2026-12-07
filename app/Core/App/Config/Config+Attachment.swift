import Foundation

extension Config {
    func hidesAttachment(of spot: String) -> Bool {
        setting(SpotPlace.attachment.key, of: spot) == ReservedSetting.hiddenAttachment
    }

    func hidesMenu(of spot: String) -> Bool {
        setting(SpotPlace.menu.key, of: spot) == ReservedSetting.hiddenAttachment
    }
}
