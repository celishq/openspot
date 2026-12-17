import OpenspotCore
import SwiftUI

struct LookSkinThumb: View {
    let coat: SpotWornSkin
    let picture: SpotSkinPicture
    let colours: Theme.Appearance

    var body: some View {
        let width = SpotTokens.panelWidth
        let parts = Self.parts(width: width)
        GeometryReader { space in
            ZStack(alignment: .topLeading) {
                ForEach(parts.indices, id: \.self) { index in
                    patch(parts[index], seed: index)
                }
            }
            .frame(width: width, height: width, alignment: .topLeading)
            .scaleEffect(space.size.width / width, anchor: .topLeading)
        }
        .aspectRatio(1, contentMode: .fit)
        .background(LinearGradient(colors: [colours.background.color, colours.background.color.mix(with: colours.ink.color, by: SpotTheme.settingsLookThumbShade)], startPoint: .top, endPoint: .bottom))
        .clipShape(SpotRoundShape(radius: SpotTokens.pageLookThumbCorner))
    }

    private func patch(_ rect: CGRect, seed: Int) -> some View {
        let bleed = coat.bleed, corner = SpotSkinPanel.corner
        let radius = min(SpotTokens.cardRadius, rect.height / 2)
        let place = rect.offsetBy(dx: corner, dy: corner)
        return SpotTheme.maskInk
            .colorEffect(coat.shader(
                of: place.offsetBy(dx: -corner, dy: -corner), inset: CGPoint(x: rect.minX + bleed, y: rect.minY + bleed), radius: radius,
                in: SpotSkinPanel.size, role: .card, seed: Skin.seed(of: "\(seed)", span: SpotTokens.skinSeedSpan), pose: SpotSkinPose(), picture: picture
            ))
            .padding(-bleed)
            .allowsHitTesting(false)
    }

    private static func parts(width: CGFloat) -> [CGRect] {
        let inset = width * SpotTokens.pageLookThumbInset, gap = width * SpotTokens.pageLookThumbGap
        let field = width * SpotTokens.pageLookThumbField
        let inner = width - inset * 2
        let side = (inner - gap) / 2, tall = (inner - field - gap * 2) / 2
        var parts = [CGRect(x: inset, y: inset, width: inner, height: field)]
        for row in 0..<2 {
            for column in 0..<2 {
                parts.append(CGRect(x: inset + CGFloat(column) * (side + gap), y: inset + field + gap + CGFloat(row) * (tall + gap), width: side, height: tall))
            }
        }
        return parts
    }
}
