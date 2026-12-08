import AppKit
import OpenspotCore
import SwiftUI

extension StoreView {
    @ViewBuilder
    func spotPage(_ page: StorePage) -> some View {
        Section {} header: {
            VStack(alignment: .leading, spacing: SpotTokens.settingsHeadingGap) {
                let picked = model?.manage.pickedItem.flatMap { $0.id == page.id ? $0 : nil }
                if picked?.hasPreview ?? true {
                    StorePreview(store: store, model: model, page: page)
                        .padding(.horizontal, -SpotTokens.pageTileBleed)
                }
                if let model, let item = picked, let offer = item.offer {
                    Button(offer.title) { model.takeOffer() }
                        .buttonStyle(.borderedProminent)
                }
                if let summary = page.summary {
                    Text(summary)
                        .font(SpotType.settingsLine)
                        .lineLimit(3)
                }
            }
            .padding(.bottom, SpotTokens.settingsHeadingGap)
            .foregroundStyle(.primary)
            .textCase(nil)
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
            lines((model?.manage.pickedItem.flatMap { $0.id == page.id ? $0.facts : nil } ?? []) + page.facts) { fact in
                LabeledContent(fact.name) {
                    Text(fact.value)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            if page.button == .edited {
                HStack {
                    Spacer(minLength: 0)
                    Button("Revert…") { Task { await store.revert(page.id) } }
                }
            }
        }
        if !page.runs.isEmpty {
            Section {} header: {
                let showsAll = allSigners == page.id
                VStack(alignment: .leading, spacing: SpotTokens.chopGap) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Signed By").font(SpotType.settingsGroup)
                        Spacer(minLength: SpotTokens.settingsValueGap)
                        if page.releases.count > 1 {
                            Button(showsAll ? "Show Less" : "Show All") { allSigners = showsAll ? nil : page.id }
                                .buttonStyle(.link)
                                .foregroundStyle(SpotTheme.accent)
                        }
                    }
                    ChopBarrelCard(runs: page.runs, releases: page.releases, showsAll: showsAll)
                        .id(page.id)
                        .padding(.horizontal, -SpotTokens.pageTileBleed)
                    Text(page.runs.count > 1 ? "Each chop signed a run of versions. Click one, drag, or press ↑ or ↓ to see who signed which. A handle is the signer's own word, and the key proves who signed." : "A handle is the signer's own word, and the key proves who signed.")
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, SpotTokens.settingsHeadingGap)
                .foregroundStyle(.primary)
                .textCase(nil)
            }
        } else {
            Section {} header: {
                VStack(alignment: .leading, spacing: SpotTokens.chopGap) {
                    Text("Signed By").font(SpotType.settingsGroup)
                    Text("Unsigned · no one vouches for this spot.")
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, SpotTokens.settingsHeadingGap)
                .foregroundStyle(.primary)
                .textCase(nil)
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
}
