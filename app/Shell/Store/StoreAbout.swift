import AppKit
import OpenspotCore
import SwiftUI

struct StoreAbout: PageView {
    let store: Store
    let model: SpotsModel?
    let page: StorePage
    @State private var areFilesFolded = true
    @State private var allSigners: String?

    var body: some View {
        if model?.manage.pickedItem?.id != page.id {
            bare {
                StorePreview(store: store, model: model, page: page)
                    .padding(.horizontal, -SpotTokens.pageTileBleed)
                    .padding(.bottom, SpotTokens.settingsHeadingGap)
            }
        }
        if let summary = page.summary {
            bare {
                Text(summary)
                    .font(SpotType.settingsPageLine)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, SpotTokens.settingsHeadingGap)
            }
        }
        if let warning = page.warning {
            Section {
                RemarkLine(remark: warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if page.trust.contains(where: { !$0.isFiles }) {
            group("What It Can Do") {
                ForEach(page.trust.filter { !$0.isFiles }, id: \.title) { line in
                    HStack(alignment: line.isUses ? .center : .firstTextBaseline, spacing: SpotTokens.settingsValueGap) {
                        Image(systemName: line.symbol)
                            .foregroundStyle(.secondary)
                            .frame(width: SpotTokens.storeMarkerWidth)
                        Text(line.title)
                            .foregroundStyle(.secondary)
                            .frame(width: SpotTokens.storeTrustTitleWidth, alignment: .leading)
                        if line.isUses, !page.uses.isEmpty {
                            WrapRow(spacing: SpotTokens.settingsChipGap) {
                                ForEach(page.uses) { UseChip(use: $0) }
                            }
                        } else {
                            MarkFill.text(line.words.joined(separator: "\n"))
                                .textRenderer(MarkFill(fill: SpotTheme.ink.opacity(SpotTheme.track).color))
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        group("Information") {
            lines(page.facts + (model?.manage.pickedItem.flatMap { $0.id == page.id ? $0.facts : nil } ?? [])) { fact in
                LabeledContent(fact.name) {
                    Text(fact.value)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            signers
            if page.button == .edited {
                HStack {
                    Spacer(minLength: 0)
                    Button("Revert…") { Task { await store.revert(page.id) } }
                }
            }
        }
        if !page.files.isEmpty {
            folding("Files", page.files, isFolded: $areFilesFolded) { file in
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

    @ViewBuilder
    private var signers: some View {
        let showsAll = allSigners == page.id
        HStack(alignment: .firstTextBaseline) {
            Text(page.signedLine)
            Spacer(minLength: SpotTokens.settingsValueGap)
            if !page.runs.isEmpty {
                Button(showsAll ? "Hide Signers" : "Show Signers") { allSigners = showsAll ? nil : page.id }
                    .buttonStyle(.link)
                    .foregroundStyle(SpotTheme.accent)
            }
        }
        if showsAll, !page.runs.isEmpty {
            VStack(alignment: .leading, spacing: SpotTokens.chopGap) {
                ChopBarrelCard(runs: page.runs, releases: page.releases, showsAll: true)
                    .id(page.id)
                Text(page.runs.count > 1 ? "Each chop signed a run of versions. Click one, drag, or press ↑ or ↓ to see who signed which. A handle is the signer's own word, and the key proves who signed." : "A handle is the signer's own word, and the key proves who signed.")
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
