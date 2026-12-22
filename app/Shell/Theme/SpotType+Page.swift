import SwiftUI

extension SpotType {
    static let scaleBody: CGFloat = 13
    static let scaleCaption: CGFloat = 11
    static let scaleTitle: CGFloat = 22
    static let pageBadge = Font.system(size: scaleCaption, weight: .semibold)
    static let pageChevron = Font.system(size: scaleCaption, weight: .semibold)
    static let pageCap = Font.system(size: scaleCaption, weight: .medium)
    static let groupHead = Font.system(size: scaleCaption, weight: .bold)
    static func pageOwnedKey(unit: CGFloat) -> Font {
        .system(size: min(scaleCaption - 2, unit * pageOwnedKeyShare), weight: .medium)
    }

    static let pageOwnedKeyShare: CGFloat = 0.32
    static let pageLine = Font.system(size: scaleCaption)
    @MainActor static let tileTitle = NSFont.systemFont(ofSize: scaleBody, weight: .semibold)
    @MainActor static let tileLine = NSFont.systemFont(ofSize: scaleCaption)
    @MainActor static let tileMark = NSFont.systemFont(ofSize: scaleCaption, weight: .medium)
    @MainActor static let tileBadge = NSFont.systemFont(ofSize: scaleCaption, weight: .semibold)
    static let pageTitle = Font.system(size: scaleTitle, weight: .bold)
    static let pageGroup = Font.system(size: scaleBody, weight: .bold)
    static let pageHero = Font.system(size: scaleTitle, weight: .bold)
    static let lookTitle = Font.title3.weight(.semibold)
    static let pageCompactTitle = Font.title3
    static let pageLead = Font.system(size: scaleBody)
    static let pageToolbarTitle = Font.system(size: scaleBody, weight: .semibold)
    static let pageFact = Font.system(size: scaleTitle)
    static let pageEmptySymbol = Font.system(size: 32, weight: .light)
    static let hubSlotSymbol = Font.system(size: scaleTitle, weight: .medium)
    static let pageTileShare: CGFloat = 0.52
    static let pageTileBox: CGFloat = 0.7
    static let pageTileWeight = Font.Weight.medium
    static let pageGlyphShare: CGFloat = 0.55

    static func pageTile(side: CGFloat) -> Font {
        .system(size: side * pageTileShare, weight: .medium)
    }

    static func pageGlyph(side: CGFloat) -> Font {
        .system(size: side * pageGlyphShare)
    }
}
