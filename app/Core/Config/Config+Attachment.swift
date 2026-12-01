import Foundation

extension Config {
    func hidesAttachment(of spot: String) -> Bool {
        setting(SpotPlace.attachment.key, of: spot) == ReservedSetting.hiddenAttachment
    }
}
