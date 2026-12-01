import AppKit
import OpenspotCore
import SwiftUI

extension StoreView {
    @ViewBuilder
    var placePage: some View {
        let source = store.place.source
        title(.heading, EmptyView(), store.title, placeLine(source)) {}
        if let source, store.state(of: source) == .unfetched {
            group(nil) {
                plain("Openspot cannot reach GitHub for \(source.name) yet. Try again, or remove the store.")
                HStack {
                    Spacer(minLength: 0)
                    Button("Remove") { Task { await store.removeSource(source) } }
                    Button("Try Again") { Task { await store.retry(source) } }
                        .buttonStyle(.borderedProminent)
                }
            }
        } else if let source, store.state(of: source) == .gone {
            group(nil) {
                plain("Openspot cannot find \(source.url.path). Locate the folder, or remove the store. The spots you got from it stay.")
                HStack {
                    Spacer(minLength: 0)
                    Button("Remove") { Task { await store.removeSource(source) } }
                    Button("Locate…") {
                        Task {
                            guard let folder = await SpotFolderPick.pick() else { return }
                            await store.locate(source, at: folder)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        } else if store.cards.isEmpty {
            group(nil) {
                plain(store.query.isEmpty ? "No spots here yet." : "No spot here matches “\(store.query)”.")
                if !store.query.isEmpty {
                    Button("Clear Search") { store.search("") }
                }
            }
        } else if source != nil {
            tiles(note: "Drag a spot to My spots to install it.") {
                ForEach(store.cards) { card in StoreTile(store: store, card: card, drag: drag) }
            }
        } else {
            ForEach(store.groups) { shelf in
                group(shelf.title) {
                    lines(shelf.cards) { card in cardLine(card) }
                }
            }
        }
    }

    private func placeLine(_ source: StoreSource?) -> String {
        guard let source else { return "" }
        return source.isBuiltIn ? "Spots made to show what Openspot can do." : source.address
    }

    private func cardLine(_ card: StoreCard) -> some View {
        row(action: { Task { await store.open(card.id) } }) {
            SettingsSpotIcon(spot: card.spot, side: SpotTokens.settingsRowTile)
            titled(card.spot.name, card.spot.subtitle ?? " ")
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            Text(card.author ?? "Unsigned")
                .foregroundStyle(.secondary)
            switch card.mark {
            case .update:
                Button("Update") { Task { await store.update(card.id) } }
            case .edited:
                Text("Edited")
                    .foregroundStyle(.secondary)
            case .core, .installed, nil:
                EmptyView()
            }
            chevron
        }
        .contextMenu { StoreSpotMenu(store: store, model: model, id: card.id, spot: card.spot, isCore: card.mark == .core, opens: true) }
    }

    @ViewBuilder
    private func pageIcon(_ page: StorePage) -> some View {
        if page.isFile {
            SpotFilePicture(glyph: page.spot.symbol, side: SpotTokens.storeFilePicture)
        } else {
            SettingsSpotIcon(spot: page.spot, side: SpotTokens.settingsCompactTile)
        }
    }

    @ViewBuilder
    func spotPage(_ page: StorePage) -> some View {
        let preview = sample.flatMap { $0.id == page.id ? StorePreview(face: $0.output.face, spot: page.spot) : nil } ?? page.preview
        title(.header, pageIcon(page), page.spot.name, pageLine(page)) {
            if page.button != .install {
                Text(badge(page.button))
                    .foregroundStyle(.secondary)
            }
            if sample?.id == page.id, model != nil {
                Button("Try") { isTrying = true }
                    .buttonStyle(.bordered)
            }
            button(page)
        }
        Section {} header: {
            StoreSizes(spot: page.spot, face: preview.face, sizes: [preview.size], width: SpotTokens.storeRowWidth)
                .offset(x: -SpotTokens.pageTileBleed)
                .padding(.bottom, SpotTokens.settingsHeadingGap)
                .foregroundStyle(.primary)
                .textCase(nil)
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
        group("About") {
            StoreReadmeView(blocks: page.shown, readme: page.readme, name: page.spot.name)
                .id(page.id)
                .frame(maxWidth: SpotTokens.storeReadWidth, alignment: .leading)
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
                            KeyFill.text(line.words.joined(separator: "\n"))
                                .textRenderer(KeyFill(fill: SpotTheme.ink.opacity(SpotTheme.track).color))
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                        Spacer(minLength: 0)
                    }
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

    private func pageLine(_ page: StorePage) -> String {
        let state = page.button == .edited ? "Edited, updates paused" : page.updated
        return ([page.from] + [state].compactMap { $0 }).filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder
    private func button(_ page: StorePage) -> some View {
        switch page.button {
        case .install:
            Button { Task { await store.installPage() } } label: { action("Install") }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        case .update, .edited, .installed, .locked:
            if page.button == .update {
                Button { Task { await store.update(page.id) } } label: { action("Update") }
                    .buttonStyle(.borderedProminent)
            } else if let model {
                Button { model.openSpot(page.id) } label: { action("Open") }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            Menu {
                StoreSpotMenu(store: store, model: model, id: page.id, spot: page.spot, isCore: page.button == .locked, opens: page.button == .update)
                if page.button == .edited {
                    Button("Revert…") { Task { await store.revert(page.id) } }
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .frame(width: SpotTokens.storeActionHeight, height: SpotTokens.storeActionHeight)
            .background(SpotTheme.ink.opacity(SpotTheme.hover), in: Capsule())
            .contentShape(Capsule())
            .help("More")
        }
    }

    private func action(_ title: String) -> some View {
        Text(title)
            .frame(minWidth: SpotTokens.storePrimaryWidth)
    }

    private func badge(_ button: StoreButton) -> String {
        switch button {
        case .edited: "Edited"
        case .install, .installed, .update, .locked: "Installed"
        }
    }

    @ViewBuilder
    var trySheet: some View {
        if let model, let page = store.page, let sample, sample.id == page.id {
            StoreTry(model: model, spot: page.spot, output: sample.output, hasSheet: sample.hasSheet) { isTrying = false }
        }
    }

    func loadSample() async {
        guard let model, let page = store.page, page.hasSample else { return }
        guard let output = await SpotSample.output(of: page.spot, runsScript: page.runsSample, runs: model.runs), store.page?.id == page.id else { return }
        sample = StoreSample(id: page.id, output: output)
    }
}
