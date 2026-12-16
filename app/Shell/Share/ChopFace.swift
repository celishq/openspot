import OpenspotCore
import SwiftUI

struct ChopFace: View {
    let key: String
    let chop: Chop
    let side: CGFloat
    var showsSeal = true
    var tilts = true
    var light = CGPoint.zero
    var layer: ChopLayer?
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotIsShown) private var isShown
    @State private var pointer: CGPoint?
    @State private var tilt = CardTilt()
    @State private var loaded: ChopPictures?

    private var pictures: ChopPictures? {
        ChopPictureStore.shared.cached(chop, withNormal: layer == .relief) ?? loaded
    }

    var body: some View {
        let look = KeyLook(key: key)
        let seal = side * SpotTokens.chopSealShare
        TimelineView(.animation(paused: !moves || !isShown || !tilts)) { context in
            let lean = moves && tilts ? tilt.next(toward: pointer, at: context.date.timeIntervalSinceReferenceDate) : .zero
            drawn(look, lean: lean)
            .rotation3DEffect(.degrees(lean.x * MotionTokens.cardTurn), axis: (x: 0, y: 1, z: 0), perspective: MotionTokens.cardPerspective)
            .rotation3DEffect(.degrees(-lean.y * MotionTokens.cardLean), axis: (x: 1, y: 0, z: 0), perspective: MotionTokens.cardPerspective)
            .shadow(color: tilts ? SpotTheme.chopShadow : .clear, radius: SpotTokens.chopShadow, y: SpotTokens.chopShadowDrop)
        }
        .frame(width: side, height: side)
        .spotShown(pictures != nil)
        .overlay(alignment: .bottomTrailing) {
            if showsSeal {
                ChopSeal(look: look, side: seal).offset(x: seal * SpotTokens.chopSealReach, y: seal * SpotTokens.chopSealReach)
            }
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let at): pointer = CardTilt.pointer(at: at, side: side)
            case .ended: pointer = nil
            }
        }
        .spotLoad(id: chop) { loaded = await ChopPictureStore.shared.pictures(of: chop, withNormal: layer == .relief) }
    }

    @ViewBuilder
    private func drawn(_ look: KeyLook, lean: CGPoint) -> some View {
        let glow = tilts ? lean : light
        switch layer {
        case nil: cut(lit(surface(look, tilt: lean).frame(width: side, height: side), tilt: glow))
        case .shape: cut(Rectangle().fill(.secondary).frame(width: side, height: side))
        case .body: cut(surface(look, tilt: glow, isBodyAlone: true).frame(width: side, height: side))
        case .relief:
            cut(ZStack {
                SpotTheme.chopNormalLevel
                if chop.relief != .flat, let normal = pictures?.normal { Image(nsImage: normal).resizable() }
            }
            .frame(width: side, height: side))
        case .finish:
            cut(ZStack {
                Rectangle().fill(.quaternary)
                if chop.hasFoil { foil(look, tilt: glow).opacity(chop.shine) }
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
        if let shape = pictures?.shape {
            content.mask(Image(nsImage: shape).resizable().frame(width: side, height: side))
        } else {
            content.clipShape(ChopScallop())
        }
    }

    @ViewBuilder
    private func surface(_ look: KeyLook, tilt: CGPoint, isBodyAlone: Bool = false) -> some View {
        let foil = foil(look, tilt: tilt)
        if let body = pictures?.body {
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
        if let mask = pictures?.mask {
            foil.mask(Image(nsImage: mask).resizable().frame(width: side, height: side).luminanceToAlpha())
        } else {
            foil
        }
    }

    @ViewBuilder
    private func lit(_ content: some View, tilt: CGPoint) -> some View {
        if let art = pictures?.art {
            content.drawingGroup().colorEffect(ShaderLibrary.default.relief(
                .float2(CGSize(width: side, height: side)), .float2(tilt), .float(chop.signedDepth),
                .float(chop.relief == .flat ? SpotTheme.chopFlat : 0), .float(chop.artIsShape ? 1 : 0),
                .float(chop.artIsNormal ? 1 : 0), .image(Image(nsImage: art))
            ))
        } else {
            content
        }
    }
}
