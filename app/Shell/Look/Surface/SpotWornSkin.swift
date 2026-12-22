import OpenspotCore
import SwiftUI

struct SpotWornSkin: Equatable, Sendable {
    let skin: Skin
    let picture: SpotSkinPicture?

    var isLight: Bool { picture?.facts.isLight ?? false }

    var hasSurface: Bool { picture != nil }

    var hasPhoto: Bool { picture?.key.picture != nil }

    func lying(on base: SpotWornSkin?) -> SpotWornSkin {
        guard picture == nil, !skin.isBare, let base, base.hasSurface else { return self }
        return SpotWornSkin(skin: skin.lying(on: base.skin), picture: base.picture)
    }

    var bleed: CGFloat {
        skin.material == .soft ? skin[.fluffiness] * SpotTokens.skinBleedReach + SpotTokens.skinBleedRoom : SpotTokens.skinBleedRoom
    }

    func shader(of frame: CGRect, inset: CGPoint, radius: CGFloat, in panel: CGSize, role: SpotSkinRole, seed: CGPoint, pose: SpotSkinPose, picture: SpotSkinPicture) -> Shader {
        let place = (role == .sheet ? skin.onSheet : skin).place(of: frame, in: panel, seed: seed, facts: picture.facts)
        let fluff = min(skin[.fluffiness], frame.height * SpotTokens.skinFluffShare)
        let unit = SpotTokens.skinUnit
        let shade = hasPhoto ? (role == .card ? skin[.dim] : SpotTokens.skinSheetDim) * (isLight ? -1 : 1) : 0
        let (name, one, two): (String, Double, Double) = switch skin.material {
        case .flat: ("skinFlat", 0, 0)
        case .soft: ("skinSoft", fluff, skin[.density])
        case .hard: ("skinHard", skin[.chips], skin[.depth])
        case .liquid: ("skinLiquid", skin[.waviness], skin[.thickness])
        }
        return Shader(function: ShaderFunction(library: .default, name: name), arguments: [
            .float2(frame.size), .float2(inset), .float(radius), .float2(place.origin), .float2(seed),
            .float2(pose.at), .float(pose.nearness), .float2(CGVector(dx: skin.airiness, dy: pose.flow)), .float(pose.press),
            .float(one), .float(two), .float(skin.touchStrength), .float(shade), .float(role == .card ? 0 : SpotTokens.skinCalm),
            .float2(pose.tilt), .float2(skin[.colour], skin.material == .hard ? picture.facts.grain : skin[.shape]),
            .float2(place.tile.width / unit * (place.wraps ? -1 : 1), place.tile.height / unit),
            .float2(CGFloat(pose.columns), CGFloat(pose.rows)), .floatArray(pose.values), .image(picture.atlas)
        ])
    }
}
