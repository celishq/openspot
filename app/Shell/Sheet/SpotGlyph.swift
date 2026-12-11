import OpenspotCore
import SwiftUI

struct SpotGlyph: View {
    let entry: SpotsModel.Entry
    var showsDisc = true
    var icon: Icon?
    @Environment(\.spotIsOnSolid) private var isOnSolid

    static func showsDisc(on size: SpotSize, isSolid: Bool) -> Bool {
        size != .small && !isSolid
    }

    @ViewBuilder
    var body: some View {
        if let icon {
            symbol(icon, pulses: false)
        } else {
            switch entry.glyph {
            case .picture:
                SpotItemIcon(icon: entry.spot.fileIcon, glyph: entry.spot.glyph, symbol: nil, size: SpotTokens.glyph)
            case .working(let icon):
                symbol(icon, pulses: true)
            case .symbol(let name):
                symbol(.symbol(name), pulses: false)
            }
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
