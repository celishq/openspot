import OpenspotCore
import SwiftUI

struct StoreReadmeView: View {
    let blocks: [ReadmeBlock]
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
                case .text(let paragraphs):
                    StoreReadmeText(paragraphs)
                case .list(let items):
                    VStack(alignment: .leading, spacing: SpotTokens.storeTileLineGap) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                Text(item.marker)
                                    .foregroundStyle(.secondary)
                                    .frame(width: SpotTokens.storeMarkerWidth, alignment: .leading)
                                StoreReadmeText(item.text)
                            }
                            .padding(.leading, CGFloat(item.depth) * SpotTokens.storeMarkerWidth)
                        }
                    }
                case .quote(let text):
                    StoreReadmeText(text)
                        .foregroundStyle(.secondary)
                        .padding(.leading, SpotTokens.storeCodePadding)
                        .overlay(alignment: .leading) {
                            Rectangle()
                                .fill(SpotTheme.ink.opacity(SpotTheme.track))
                                .frame(width: SpotTokens.storeQuoteBar)
                        }
                case .code(let text):
                    Text(text)
                        .font(SpotType.readmeCode)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(SpotTokens.storeCodePadding)
                        .background(SpotTheme.ink.opacity(SpotTheme.track), in: SpotRoundShape(radius: SpotTokens.mediaRadius))
                case .table(let rows):
                    Grid(alignment: .leading, horizontalSpacing: SpotTokens.storeTableGap, verticalSpacing: SpotTokens.storeTileLineGap) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                            GridRow {
                                ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                                    StoreReadmeText(cell).font(index == 0 ? SpotType.readmeStrong : SpotType.body)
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
        }
        .font(SpotType.body)
        .textSelection(.enabled)
        .frame(maxWidth: SpotTokens.storeReadWidth, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            if !blocks.isEmpty {
                Button {
                    try? SpotClipboard().copy(text: readme)
                    isCopied = true
                } label: {
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help(isCopied ? "Copied" : "Copy the readme")
            }
        }
    }
}
