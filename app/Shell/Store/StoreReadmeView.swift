import OpenspotCore
import SwiftUI

struct StoreReadmeView: View {
    let blocks: [StoreReadmeBlock]
    let readme: String
    let name: String
    @State private var isCopied = false

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.storeBlockGap) {
            if blocks.isEmpty {
                Text("\(name) has no readme yet.")
                    .foregroundStyle(SpotTheme.ink.opacity(SpotTheme.secondary))
            }
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .text(let text):
                    StoreReadmeText(text)
                case .list(let items):
                    VStack(alignment: .leading, spacing: SpotTokens.storeTileLineGap) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                Text(item.marker)
                                    .foregroundStyle(.secondary)
                                    .frame(width: SpotTokens.storeMarkerWidth, alignment: .leading)
                                Text(item.text)
                            }
                            .padding(.leading, CGFloat(item.depth) * SpotTokens.storeMarkerWidth)
                        }
                    }
                case .quote(let text):
                    Text(text)
                        .foregroundStyle(.secondary)
                        .padding(.leading, SpotTokens.storeCodePadding)
                        .overlay(alignment: .leading) {
                            Rectangle()
                                .fill(SpotTheme.ink.opacity(SpotTheme.hover))
                                .frame(width: SpotTokens.storeQuoteBar)
                        }
                case .code(let text):
                    Text(text)
                        .font(SpotType.code)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(SpotTokens.storeCodePadding)
                        .background(SpotTheme.ink.opacity(SpotTheme.hover), in: SpotRoundShape(radius: SpotTokens.mediaRadius))
                case .table(let rows):
                    Grid(alignment: .leading, horizontalSpacing: SpotTokens.storeTableGap, verticalSpacing: SpotTokens.storeTileLineGap) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                            GridRow {
                                ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                                    Text(cell).font(index == 0 ? SpotType.strong : SpotType.body)
                                }
                            }
                            if index == 0 {
                                Divider().gridCellUnsizedAxes(.horizontal)
                            }
                        }
                    }
                case .media(let path, let caption):
                    VStack(alignment: .leading, spacing: SpotTokens.storeTileLineGap) {
                        SpotMedia(source: path)
                            .frame(maxHeight: SpotTokens.storeMediaHeight, alignment: .leading)
                        if !caption.isEmpty {
                            Text(caption)
                                .font(SpotType.detail)
                                .foregroundStyle(SpotTheme.ink.opacity(SpotTheme.secondary))
                        }
                    }
                case .rule:
                    Divider()
                }
            }
            if !blocks.isEmpty {
                Button(isCopied ? "✓ Copied" : "Copy") {
                    try? SpotClipboard().copy(text: readme)
                    isCopied = true
                }
            }
        }
        .font(SpotType.body)
        .textSelection(.enabled)
    }
}
