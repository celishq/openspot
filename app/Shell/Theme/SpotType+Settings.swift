import SwiftUI

extension SpotType {
    static let scaleBody: CGFloat = 13
    static let scaleCaption: CGFloat = 11
    static let scaleTitle: CGFloat = 22
    static let settingsBadge = Font.system(size: scaleCaption, weight: .semibold)
    static let settingsChevron = Font.system(size: scaleCaption, weight: .semibold)
    static let settingsCap = Font.system(size: scaleCaption, weight: .medium)
    static let groupHead = Font.system(size: scaleCaption, weight: .bold)
    static let settingsLine = Font.system(size: scaleCaption)
    static let settingsTitle = Font.system(size: scaleTitle, weight: .bold)
    static let settingsGroup = Font.system(size: scaleBody, weight: .bold)
    static let settingsHero = Font.system(size: scaleTitle, weight: .bold)
    static let settingsCompactTitle = Font.title3
    static let settingsPageLine = Font.system(size: scaleBody)
    static let settingsPageTitle = Font.system(size: scaleBody, weight: .semibold)
    static let settingsFact = Font.system(size: scaleTitle)
    static let settingsEmptySymbol = Font.system(size: 32, weight: .light)
    static let hubSlotSymbol = Font.system(size: scaleTitle, weight: .medium)
    static let settingsTileShare: CGFloat = 0.52
    static let settingsTileBox: CGFloat = 0.7
    static let settingsTileWeight = Font.Weight.medium
    static let settingsGlyphShare: CGFloat = 0.55

    static func settingsTile(side: CGFloat) -> Font {
        .system(size: side * settingsTileShare, weight: .medium)
    }

    static func settingsGlyph(side: CGFloat) -> Font {
        .system(size: side * settingsGlyphShare)
    }
}
