import OpenspotCore
import SwiftUI

struct PlaygroundView: PageView {
    let playground: Playground

    var body: some View {
        PageWindow(
            title: playground.title,
            page: shown,
            visit: playground.trail.now.visit,
            reveal: PageTitle.heading.reveal,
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
        title(.heading, EmptyView(), page.title, page.detail) {}
        Section {} header: {
            PlaygroundSheet(output: playground.output, title: page.title)
                .frame(maxWidth: .infinity)
                .textCase(nil)
        }
        group("Frame") {
            TextEditor(text: Binding(get: { playground.text }, set: { playground.edit($0) }))
                .font(SpotType.code)
                .scrollContentBackground(.hidden)
                .autocorrectionDisabled()
                .frame(height: SpotTokens.playgroundEditorHeight)
        }
        group("Faults") {
            if playground.faults.isEmpty {
                Text("No faults")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(playground.faults.enumerated()), id: \.offset) { _, fault in
                Text(fault)
                    .font(SpotType.code)
                    .foregroundStyle(SpotTheme.warn)
                    .textSelection(.enabled)
            }
        }
        if page.place.kind == .mine {
            group(nil) {
                Button("Remove Frame", role: .destructive) { playground.remove(page.place) }
            }
        }
    }

    private var found: some View {
        group(playground.found.isEmpty ? "No page matches" : "Pages") {
            ForEach(playground.found) { page in
                Button {
                    playground.go(page.place)
                } label: {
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
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
