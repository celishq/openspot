import OpenspotCore
import SwiftUI

struct TimelineAppIcon: View {
    let record: TimelineRecord
    let look: TimelineSpotLook?
    let side: CGFloat

    var body: some View {
        switch (record.icon, record.kind) {
        case (let path?, _): AppIcon(path: path, side: side)
        case (nil, .failure): IconTile(symbol: "exclamationmark.triangle.fill", color: SpotTheme.timelineFailure, side: side)
        case (nil, .secret): IconTile(symbol: "key.fill", color: SpotTheme.timelineSecret, side: side)
        default: IconTile(symbol: look?.shownSymbol ?? "doc.on.clipboard", color: look?.colour ?? SpotTheme.settingsSpot(record.spot), side: side)
        }
    }
}
