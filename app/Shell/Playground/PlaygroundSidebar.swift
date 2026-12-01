import OpenspotCore
import SwiftUI

struct PlaygroundSidebar: View {
    let playground: Playground

    var body: some View {
        List(selection: Binding(get: { playground.query.isEmpty ? playground.page.place : nil }, set: { if let place = $0 { playground.go(place) } })) {
            if !playground.mine.isEmpty {
                Section("My frames") {
                    ForEach(playground.mine) { page in
                        Text(page.title)
                            .tag(page.place)
                            .contextMenu {
                                Button("Remove Frame") { playground.remove(page.place) }
                            }
                    }
                }
            }
            Section("Blocks") {
                ForEach(playground.blocks) { Text($0.title).tag($0.place) }
            }
            Section("Examples") {
                ForEach(playground.examples) { Text($0.title).tag($0.place) }
            }
        }
        .listStyle(.sidebar)
        .tint(SpotTheme.settingsSelection)
        .safeAreaInset(edge: .bottom) { newFrame }
    }

    private var newFrame: some View {
        Button {
            playground.makeFrame()
        } label: {
            Label("New Frame", systemImage: "plus")
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .keyboardShortcut("n")
        .help("A frame of your own, from the page you see")
        .padding(SpotTokens.settingsAccountInset)
    }
}
