import AppKit
import OpenspotCore
import SwiftUI

extension PageView {
    @ViewBuilder
    func informationRows(_ facts: [ManageFact], signedLine: String, page: StorePage?, allSigners: Binding<String?>) -> some View {
        lines(facts) { fact in
            LabeledContent(fact.name) {
                Text(fact.value)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        let runs = page?.runs ?? []
        let showsAll = page != nil && allSigners.wrappedValue == page?.id
        HStack(alignment: .firstTextBaseline) {
            Text(signedLine)
            Spacer(minLength: SpotTokens.settingsValueGap)
            if let page, !runs.isEmpty {
                Button(showsAll ? "Hide Signers" : "Show Signers") { allSigners.wrappedValue = showsAll ? nil : page.id }
                    .buttonStyle(.link)
                    .foregroundStyle(SpotTheme.accent)
            }
        }
        if let page, showsAll, !runs.isEmpty {
            VStack(alignment: .leading, spacing: SpotTokens.chopGap) {
                ChopBarrelCard(runs: runs, releases: page.releases, showsAll: true)
                    .id(page.id)
                Text(runs.count > 1 ? "Each chop signed a run of versions. Click one, drag, or press ↑ or ↓ to see who signed which. A handle is the signer's own word, and the key proves who signed." : "A handle is the signer's own word, and the key proves who signed.")
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    func filesGroup(_ files: [StoreFile], isFolded: Binding<Bool>) -> some View {
        folding("Files", files, isFolded: isFolded) { file in
            row(action: { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }) {
                Image(systemName: file.symbol)
                    .foregroundStyle(.secondary)
                    .frame(width: SpotTokens.storeMarkerWidth)
                Text(file.name)
                Spacer(minLength: SpotTokens.settingsTrailingGap)
                Text(file.size)
                    .foregroundStyle(.secondary)
            }
            .help("Show in Finder")
        }
    }
}
