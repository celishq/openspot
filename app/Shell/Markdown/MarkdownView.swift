import OpenspotCore
import SwiftUI

struct MarkdownView: View {
    let blocks: [MarkdownBlock]

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.markdownBlockGap) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .text(let paragraphs):
                    MarkdownText(paragraphs)
                case .list(let items):
                    VStack(alignment: .leading, spacing: SpotTokens.markdownLineGap) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                marker(of: item)
                                    .foregroundStyle(.secondary)
                                    .frame(width: SpotTokens.markdownMarkerWidth, alignment: .leading)
                                MarkdownText(item.text)
                            }
                            .padding(.leading, CGFloat(item.depth) * SpotTokens.markdownMarkerWidth)
                        }
                    }
                case .quote(let text):
                    MarkdownText(text)
                        .foregroundStyle(.secondary)
                        .padding(.leading, SpotTokens.markdownCodePadding)
                        .overlay(alignment: .leading) {
                            Rectangle()
                                .fill(SpotTheme.ink.opacity(SpotTheme.track))
                                .frame(width: SpotTokens.markdownQuoteBar)
                        }
                case .code(let text):
                    Text(text)
                        .font(SpotType.markdownCode)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(SpotTokens.markdownCodePadding)
                        .background(SpotTheme.ink.opacity(SpotTheme.track), in: SpotRoundShape(radius: SpotTokens.mediaRadius))
                case .table(let rows):
                    Grid(alignment: .leading, horizontalSpacing: SpotTokens.markdownTableGap, verticalSpacing: SpotTokens.markdownLineGap) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                            GridRow {
                                ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                                    MarkdownText(cell).font(index == 0 ? SpotType.markdownStrong : SpotType.body)
                                }
                            }
                            if index == 0 {
                                Divider().gridCellUnsizedAxes(.horizontal)
                            }
                        }
                    }
                case .media(let path, let caption):
                    VStack(alignment: .leading, spacing: SpotTokens.markdownLineGap) {
                        SpotMedia(source: path)
                            .frame(maxHeight: SpotTokens.markdownMediaHeight, alignment: .leading)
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
        .multilineTextAlignment(.leading)
    }

    private func marker(of item: MarkdownBlock.Item) -> Text {
        guard let isDone = item.isDone else { return Text(item.marker) }
        return Text(Image(systemName: isDone ? "checkmark.square.fill" : "square"))
            .accessibilityLabel(isDone ? "Done" : "To do")
    }
}
