import OpenspotCore
import SwiftUI

struct ChopFace: View {
    let key: String
    let chop: Chop
    let side: CGFloat
    var light = CGPoint.zero
    var layer: ChopLayer?
    @State private var loaded: ChopPictures?

    private var pictures: ChopPictures? {
        ChopPictureStore.shared.cached(chop, withNormal: layer == .relief) ?? loaded
    }

    var body: some View {
        drawn(KeyLook(key: key))
        .frame(width: side, height: side)
        .spotShown(pictures != nil)
        .spotLoad(id: chop) { loaded = await ChopPictureStore.shared.pictures(of: chop, withNormal: layer == .relief) }
    }

    @ViewBuilder
    private func drawn(_ look: KeyLook) -> some View {
        switch layer {
        case nil: cut(lit(surface(look, tilt: .zero).frame(width: side, height: side), tilt: light))
        case .shape: cut(Rectangle().fill(.secondary).frame(width: side, height: side))
        case .body: cut(surface(look, tilt: light, isBodyAlone: true).frame(width: side, height: side))
        case .relief:
            cut(ZStack {
                SpotTheme.chopNormalLevel
                if chop.relief != .flat, let normal = pictures?.normal { Image(nsImage: normal).resizable() }
            }
            .frame(width: side, height: side))
        case .finish:
            cut(ZStack {
                Rectangle().fill(.quaternary)
                if chop.hasFoil { foil(look, tilt: light).opacity(chop.shine) }
            }
            .frame(width: side, height: side))
        }
    }

    private func foil(_ look: KeyLook, tilt: CGPoint) -> some View {
        masked(Rectangle().fill(SpotTheme.foilBase).colorEffect(look.shader(size: CGSize(width: side, height: side), tilt: tilt))
            .saturation(chop.hasFoilColor ? SpotTheme.chopFoilColor : SpotTheme.chopSheenColor))
    }

    @ViewBuilder
    private func cut(_ content: some View) -> some View {
        if let shape = pictures?.layers[.shape] {
            content.mask(Image(nsImage: shape).resizable().frame(width: side, height: side))
        } else {
            content.clipShape(ChopScallop())
        }
    }

    @ViewBuilder
    private func surface(_ look: KeyLook, tilt: CGPoint, isBodyAlone: Bool = false) -> some View {
        let foil = foil(look, tilt: tilt)
        if let body = pictures?.layers[.body] {
            ZStack {
                Image(nsImage: body).resizable().scaledToFill().frame(width: side, height: side).clipped()
                if chop.hasFoil, !isBodyAlone { foil.blendMode(.overlay).opacity(SpotTheme.chopFoilOverBody * chop.shine) }
            }
        } else if isBodyAlone {
            Rectangle().fill(SpotTheme.foilBase).colorEffect(look.shader(size: CGSize(width: side, height: side), tilt: tilt)).saturation(SpotTheme.chopFoilColor)
        } else if chop.hasFoil {
            ZStack {
                SpotTheme.foilBase
                foil.opacity(chop.shine)
            }
        } else {
            SpotTheme.foilBase
        }
    }

    @ViewBuilder
    private func masked(_ foil: some View) -> some View {
        if let mask = pictures?.layers[.finish] {
            foil.mask(Image(nsImage: mask).resizable().frame(width: side, height: side).luminanceToAlpha())
        } else {
            foil
        }
    }

    @ViewBuilder
    private func lit(_ content: some View, tilt: CGPoint) -> some View {
        if let relief = pictures?.layers[.relief] {
            content.drawingGroup().colorEffect(ShaderLibrary.default.relief(
                .float2(CGSize(width: side, height: side)), .float2(tilt), .float(chop.signedDepth),
                .float(chop.relief == .flat ? SpotTheme.chopFlat : 0), .float(chop.reliefIsShape ? 1 : 0),
                .float(chop.reliefIsNormal ? 1 : 0), .image(Image(nsImage: relief))
            ))
        } else {
            content
        }
    }
}
