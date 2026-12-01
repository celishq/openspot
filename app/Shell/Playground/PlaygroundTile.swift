import OpenspotCore
import SwiftUI

struct PlaygroundTile: View {
    let kind: PlaygroundPlace.Kind
    let side: CGFloat

    var body: some View {
        switch kind {
        case .block: SettingsTile(symbol: "square.on.square", color: SpotTheme.playgroundBlock, side: side)
        case .example: SettingsTile(symbol: "sparkles", color: SpotTheme.playgroundExample, side: side)
        case .mine: SettingsTile(symbol: "pencil", color: SpotTheme.playgroundMine, side: side)
        }
    }
}
