import OpenspotCore
import SwiftUI

struct SpotIcon: View {
    let spot: Spot
    let side: CGFloat

    var body: some View {
        switch spot.icon {
        case .file(let path) where path.hasSuffix(".app"): AppIcon(path: path, side: side)
        case .file, .image: SpotItemIcon(icon: spot.icon, size: side)
        case .logo(let logo): LogoTile(logo: logo, side: side)
        case .glyph(let glyph): IconTile(color: color, side: side) { Text(glyph).font(SpotType.pageGlyph(side: side)) }
        case .symbol, .color, nil: IconTile(symbol: spot.symbol, color: color, side: side)
        }
    }

    private var color: Color {
        SpotTheme.settingsSpot(spot.id, symbol: spot.symbol)
    }
}
