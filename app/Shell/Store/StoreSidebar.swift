import AppKit
import OpenspotCore
import SwiftUI

struct StoreSidebar: View {
    let store: Store
    let drag: StoreDrag
    @State private var isAdding = false

    var body: some View {
        List(selection: Binding(get: { store.place }, set: { if let place = $0 { store.choose(place) } })) {
            mine
                .tag(StorePlace.mine)
                .simultaneousGesture(TapGesture().onEnded { leavePage(at: .mine) })
            Section("Stores") {
                ForEach(store.sources, id: \.self) { source in
                    sourceRow(source)
                        .tag(StorePlace.source(source))
                        .simultaneousGesture(TapGesture().onEnded { leavePage(at: .source(source)) })
                        .contextMenu {
                            if let link = source.link, let address = URL(string: link.address) {
                                Button("Open on GitHub") { NSWorkspace.shared.open(address) }
                            } else {
                                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([source.url]) }
                            }
                            if source.canRemove {
                                Button("Remove Store") { Task { await store.removeSource(source) } }
                            }
                        }
                }
            }
        }
        .listStyle(.sidebar)
        .tint(SpotTheme.settingsSelection)
        .safeAreaInset(edge: .bottom) { addSource }
    }

    private func leavePage(at place: StorePlace) {
        guard store.page != nil, store.place == place else { return }
        store.choose(place)
    }

    private var mine: some View {
        PageSidebarRow(title: "My spots") {
            SettingsTile(symbol: "house.fill", color: SpotTheme.storeMine, side: SpotTokens.settingsSectionTile)
        } trailing: {
            if drag.isOverTarget {
                Text("Drop to install")
                    .font(SpotType.settingsLine)
            }
        }
        .listRowBackground(drag.isOverTarget ? SpotTheme.settingsSelection.opacity(SpotTheme.storeDropFill) : nil)
        .background(StoreTarget { drag.take(target: $0) })
    }

    private func sourceRow(_ source: StoreSource) -> some View {
        let state = store.state(of: source)
        return PageSidebarRow(title: source.name) {
            if source.isBuiltIn {
                AppIconTile(side: SpotTokens.settingsSectionTile)
            } else {
                SettingsTile(symbol: state == .gone ? "questionmark.folder.fill" : source.symbol, color: SpotTheme.storeSource(source), side: SpotTokens.settingsSectionTile)
            }
        } trailing: {
            if let mark = state.mark {
                Text(mark)
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var addSource: some View {
        Button {
            isAdding = true
        } label: {
            Label("Add Store…", systemImage: "plus")
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .padding(SpotTokens.settingsAccountInset)
        .sheet(isPresented: $isAdding) { StoreAddSheet(store: store, isShown: $isAdding) }
    }
}
