import OpenspotCore
import SwiftUI

struct SpotGlyph: View {
    let entry: SpotsModel.Entry
    var showsDisc = true
    @Environment(\.spotIsOnSolid) private var isOnSolid

    var body: some View {
        switch entry.glyph {
        case .picture:
            SpotItemIcon(icon: entry.spot.fileIcon, glyph: entry.spot.glyph, symbol: nil, size: SpotTokens.glyph)
        case .working(let icon):
            symbol(icon, pulses: true)
        case .symbol(let name):
            symbol(.symbol(name), pulses: false)
        }
    }

    private func symbol(_ icon: Icon, pulses: Bool) -> some View {
        NodeIcon(icon: icon, side: SpotTokens.glyph, pulses: pulses)
            .font(SpotType.glyph)
            .foregroundStyle(isOnSolid ? AnyShapeStyle(SpotTheme.glyphOnSolid) : AnyShapeStyle(SpotTheme.glassInk))
            .frame(width: SpotTokens.glyph, height: SpotTokens.glyph)
            .background(SpotTheme.ink.opacity(showsDisc ? SpotTheme.disc : 0), in: Circle())
    }
}
