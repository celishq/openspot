import OpenspotCore
import SwiftUI

struct ReadmeView: View {
    let blocks: [MarkdownBlock]
    let readme: String
    let name: String
    @State private var isCopied = false

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.markdownBlockGap) {
            if blocks.isEmpty {
                Text("\(name) has no readme yet.")
                    .foregroundStyle(SpotTheme.ink.opacity(SpotTheme.secondary))
            }
            MarkdownView(blocks: blocks)
        }
        .font(SpotType.body)
        .textSelection(.enabled)
        .frame(maxWidth: SpotTokens.readmeWidth, alignment: .leading)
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
