import OpenspotCore
import SwiftUI

struct PublisherChop: View {
    let key: String
    let chop: Chop
    let side: CGFloat
    var showsSeal = true
    var tilts = true
    var light = CGPoint.zero
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotIsShown) private var isShown
    @State private var pointer: CGPoint?
    @State private var tilt = CardTilt()
    @State private var pictures: ChopPictures?

    var body: some View {
        let look = KeyLook(key: key)
        let seal = side * SpotTokens.chopSealShare
        TimelineView(.animation(paused: !moves || !isShown || !tilts)) { context in
            let lean = moves && tilts ? tilt.next(toward: pointer, at: context.date.timeIntervalSinceReferenceDate) : .zero
            cut(lit(surface(look, tilt: lean).frame(width: side, height: side), tilt: tilts ? lean : light))
            .rotation3DEffect(.degrees(lean.x * MotionTokens.cardTurn), axis: (x: 0, y: 1, z: 0), perspective: MotionTokens.cardPerspective)
            .rotation3DEffect(.degrees(-lean.y * MotionTokens.cardLean), axis: (x: 1, y: 0, z: 0), perspective: MotionTokens.cardPerspective)
            .shadow(color: tilts ? SpotTheme.chopShadow : .clear, radius: SpotTokens.chopShadow, y: SpotTokens.chopShadowDrop)
        }
        .frame(width: side, height: side)
        .overlay(alignment: .bottomTrailing) {
            if showsSeal {
                ChopSeal(look: look, side: seal).offset(x: seal * SpotTokens.chopSealReach, y: seal * SpotTokens.chopSealReach)
            }
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let at): pointer = CGPoint(x: min(max(at.x / side * 2 - 1, -1), 1), y: min(max(at.y / side * 2 - 1, -1), 1))
            case .ended: pointer = nil
            }
        }
        .task(id: chop) { pictures = await chop.readPictures() }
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
    private func surface(_ look: KeyLook, tilt: CGPoint) -> some View {
        let foil = masked(Rectangle().fill(SpotTheme.foilBase).colorEffect(look.shader(size: CGSize(width: side, height: side), tilt: tilt))
            .saturation(chop.hasFoilColor ? SpotTheme.chopFoilColor : SpotTheme.chopSheenColor))
        if let body = pictures?.body {
            ZStack {
                Image(nsImage: body).resizable().scaledToFill().frame(width: side, height: side).clipped()
                if chop.hasFoil { foil.blendMode(.overlay).opacity(SpotTheme.chopFoilOverBody * chop.shine) }
            }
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
