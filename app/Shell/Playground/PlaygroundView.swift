import OpenspotCore
import SwiftUI

struct PlaygroundView: PageView {
    let playground: Playground

    var body: some View {
        PageWindow(
            title: playground.title,
            page: shown,
            visit: playground.trail.now.visit,
            reveal: PageTitle.header.reveal,
            width: SpotTokens.playgroundFormWidth,
            query: Binding(get: { playground.query }, set: { playground.search($0) }),
            back: playground.trail.back.isEmpty ? nil : { playground.goBack() },
            forward: playground.trail.forward.isEmpty ? nil : { playground.goForward() }
        ) {
            PlaygroundSidebar(playground: playground)
        } content: {
            if playground.query.isEmpty {
                page
            } else {
                found
            }
        }
    }

    private var shown: String {
        playground.query.isEmpty ? playground.page.place.place : "search/\(playground.query)"
    }

    @ViewBuilder
    private var page: some View {
        let page = playground.page
        title(.header, PlaygroundTile(kind: page.place.kind, side: SpotTokens.settingsCompactTile), page.title, page.detail) {
            if page.place.kind == .mine {
                Button("Remove", role: .destructive) { playground.remove(page.place) }
            }
        }
        Section {
            HStack(spacing: 0) {
                TextEditor(text: Binding(get: { playground.text }, set: { playground.edit($0) }))
                    .font(SpotType.code)
                    .scrollContentBackground(.hidden)
                    .autocorrectionDisabled()
                    .padding(SpotTokens.padding)
                    .frame(maxWidth: .infinity)
                Divider()
                Color.clear
                    .frame(width: SpotTokens.playgroundPreviewWidth)
                    .overlay { PlaygroundSheet(output: playground.output, title: page.title) }
            }
            .frame(height: SpotTokens.playgroundPaneHeight)
            .listRowInsets(EdgeInsets())
            faults
        } header: {
            Text("Frame")
                .font(SpotType.settingsGroup)
                .foregroundStyle(.primary)
        }
        if !page.keys.isEmpty {
            group("Its own keys") {
                Text(page.keys)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var faults: some View {
        if playground.faults.isEmpty {
            Label("No faults", systemImage: "checkmark.circle")
                .foregroundStyle(.secondary)
        }
        ForEach(Array(playground.faults.enumerated()), id: \.offset) { _, fault in
            Label(fault, systemImage: "exclamationmark.triangle")
                .foregroundStyle(SpotTheme.warn)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }

    private var found: some View {
        group(playground.found.isEmpty ? "No page matches" : "Pages") {
            ForEach(playground.found) { page in
                Button {
                    playground.go(page.place)
                } label: {
                    HStack(spacing: SpotTokens.settingsGroupGap) {
                        PlaygroundTile(kind: page.place.kind, side: SpotTokens.settingsSectionTile)
                        VStack(alignment: .leading, spacing: SpotTokens.settingsTitleGap) {
                            Text(page.title)
                                .foregroundStyle(.primary)
                            if !page.detail.isEmpty {
                                Text(page.detail)
                                    .font(SpotType.settingsLine)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
