import OpenspotCore
import SwiftUI

struct DialogHead<Tile: View>: View {
    let title: String
    let line: String?
    @ViewBuilder let tile: Tile

    var body: some View {
        HStack(alignment: .center, spacing: SpotTokens.dialogGap) {
            tile
                .frame(width: SpotTokens.dialogTile, height: SpotTokens.dialogTile)
            VStack(alignment: .leading, spacing: SpotType.lineGap) {
                Text(title)
                    .font(SpotType.strong)
                    .fixedSize(horizontal: false, vertical: true)
                if let line {
                    Text(line)
                        .font(SpotType.detail)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension DialogHead where Tile == IconTile<SymbolMark> {
    init(title: String, line: String?, symbol: String, color: Color) {
        self.init(title: title, line: line) { IconTile(symbol: symbol, color: color, side: SpotTokens.dialogTile) }
    }
}
