import OpenspotCore
import SwiftUI

struct LookDropMark: View {
    let model: SpotsModel
    let incoming: LookIncoming
    let frame: LookFrame?
    let radius: CGFloat

    var body: some View {
        ZStack {
            if let kind = incoming.kind, model.lookStudio.takesDrop(on: frame) {
                let shape = SpotRoundShape(radius: radius)
                shape
                    .fill(Color.accentColor.opacity(SpotTheme.settingsChosenFill))
                    .overlay(shape.strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: SpotTokens.pageLookRing, dash: [SpotTokens.lookDropDash, SpotTokens.lookDropDash])))
                    .overlay { words(of: kind) }
                    .transition(.opacity)
            }
        }
        .animation(SpotMotion.fade(isShown: incoming.kind != nil), value: incoming.kind)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [incoming, frame] in incoming.rooms[frame] = $0 }
    }

    private func words(of kind: PictureLibrary.Kind) -> some View {
        let (title, symbol) = kind == .stickers ? ("Add Sticker", LookTab.stickers.symbol) : ("Set as Picture", LookTab.picture.symbol)
        return ViewThatFits {
            Label(title, systemImage: symbol)
                .fixedSize()
                .padding(.horizontal, SpotTokens.pageRowGap)
                .padding(.vertical, SpotTokens.pageLookWords)
                .spotGlass(.regular, in: Capsule())
            Image(systemName: symbol)
                .padding(SpotTokens.pageLookWords)
                .spotGlass(.regular, in: Circle())
        }
        .font(SpotType.pageLine)
    }
}
