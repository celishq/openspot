import OpenspotCore
import SwiftUI

struct Dialog<Tile: View, Content: View, Buttons: View>: View {
    let title: String
    let line: String?
    var width = SpotTokens.pageSheetWidth
    @ViewBuilder let tile: Tile
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.dialogGap) {
            DialogHead(title: title, line: line) { tile }
            content
            DialogFoot { buttons }
        }
        .fixedSize(horizontal: false, vertical: true)
        .dialogFrame(width: width)
    }
}

extension Dialog where Tile == IconTile<SymbolMark> {
    init(title: String, line: String?, width: CGFloat = SpotTokens.pageSheetWidth, symbol: String, color: Color, @ViewBuilder content: () -> Content, @ViewBuilder buttons: () -> Buttons) {
        self.init(title: title, line: line, width: width, tile: { IconTile(symbol: symbol, color: color, side: SpotTokens.dialogTile) }, content: content, buttons: buttons)
    }
}
