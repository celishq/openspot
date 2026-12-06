import OpenspotCore
import SwiftUI

struct PlaygroundView: PageView {
    let playground: Playground

    var body: some View {
        PageWindow(
            title: playground.title,
            isTitleFixed: true,
            query: Binding(get: { playground.query }, set: { playground.search($0) }),
            back: playground.trail.back.isEmpty ? nil : { playground.goBack() },
            forward: playground.trail.forward.isEmpty ? nil : { playground.goForward() }
        ) {
            PlaygroundSidebar(playground: playground)
        } detail: { scroll in
            if playground.query.isEmpty {
                desk
            } else {
                PageForm(scroll: scroll, page: "search/\(playground.query)", visit: playground.trail.now.visit, reveal: PageTitle.heading.reveal, target: nil) { found }
            }
        }
    }

    private var desk: some View {
        VStack(spacing: 0) {
            PlaygroundHeader(playground: playground)
            Divider()
            HSplitView {
                VStack(spacing: 0) {
                    FrameEditor(text: playground.text, faults: Set(playground.faults.compactMap(\.line))) { playground.edit($0) }
                    Divider()
                    faults
                        .padding(SpotTokens.padding)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.background)
                }
                .frame(minWidth: SpotTokens.playgroundEditorMin, maxWidth: .infinity, maxHeight: .infinity)
                PlaygroundSheet(output: playground.output, title: playground.page.title)
                    .frame(minWidth: SpotTokens.playgroundStageMin, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var faults: some View {
        VStack(alignment: .leading, spacing: SpotType.lineGap) {
            if playground.faults.isEmpty {
                Label("No faults", systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
            } else {
                Text(playground.faults.count == 1 ? "1 fault" : "\(playground.faults.count) faults")
                    .font(SpotType.settingsGroup)
                    .foregroundStyle(SpotTheme.warn)
            }
            ForEach(Array(playground.faults.enumerated()), id: \.offset) { _, fault in
                HStack(alignment: .firstTextBaseline, spacing: SpotTokens.playgroundGutterGap) {
                    Text(fault.line.map { "Line \($0)" } ?? "Frame")
                        .font(SpotType.code)
                        .foregroundStyle(.secondary)
                    Text(fault.words)
                        .foregroundStyle(SpotTheme.warn)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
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
