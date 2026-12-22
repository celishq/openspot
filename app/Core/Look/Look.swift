import Foundation

public struct Look: Sendable {
    public let theme: Theme
    public let skin: Skin?
    public let cards: [String: Skin]

    public init(theme: Theme, skin: Skin?, cards: [String: Skin]) {
        self.theme = theme
        self.skin = skin
        self.cards = cards
    }

    init(theme: Theme, surfaces: ThemeSurfaces) {
        self.init(theme: theme, skin: surfaces.panel, cards: surfaces.cards)
    }
}
