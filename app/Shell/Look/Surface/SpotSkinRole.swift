import OpenspotCore
import SwiftUI

enum SpotSkinRole: Equatable, Sendable {
    case card
    case sheet
}

extension EnvironmentValues {
    @Entry var spotSkinRole = SpotSkinRole.sheet
    @Entry var spotSkinSeed = CGPoint.zero
    @Entry var spotSkinPanel: CGSize?
    @Entry var spotWearsSkin = false
    @Entry var spotOwnColours: SkinColours?
    @Entry var spotSkinHand: SpotSkinHand?
    @Entry var spotSkinSpot: String?
    @Entry var spotSkinPart: SkinSticker.Part?
    @Entry var spotSkinSize: SpotSize?
    @Entry var spotStickerModel: SpotsModel?
    @Entry var spotSkinTry: SpotSkinTry?
}
