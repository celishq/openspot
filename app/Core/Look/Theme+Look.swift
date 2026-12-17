import Foundation

extension Theme {
    public func readLook(config: ConfigFile, looks: URL) -> Look {
        let skin = Skin.worn(in: config.read())
        return Look(theme: self, skin: skin, cards: Skin.readCardLooks(of: skin, in: looks))
    }
}
