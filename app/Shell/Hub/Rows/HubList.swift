import AppKit
import OpenspotCore
import SwiftUI

struct HubList: View {
    let model: SpotsModel

    var body: some View {
        let hub = model.hub
        List(selection: Binding(get: { hub.selection.chosen }, set: { model.listSelected($0, isKey: NSApp.currentEvent?.type == .keyDown) })) {
            ForEach(hub.groups) { group in
                if group.title.isEmpty {
                    Section {
                        rows(of: group)
                    }
                } else {
                    Section(isExpanded: Binding(get: { !group.isFolded }, set: { if $0 == group.isFolded { model.fold(group.id) } })) {
                        rows(of: group)
                    } header: {
                        HubSectionTitle(group: group, model: model)
                            .padding(.leading, SpotTokens.hubHeadLead)
                            .padding(.trailing, SpotTokens.hubHeadCountInset)
                    }
                }
            }
            if let elsewhere = hub.elsewhere {
                Button { model.show(tab: elsewhere.tab) } label: {
                    Label(elsewhere.title, systemImage: elsewhere.tab.symbol)
                        .foregroundStyle(SpotTheme.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .selectionDisabled()
            }
        }
        .listStyle(.sidebar)
        .environment(\.keepsIcons, true)
        .contextMenu(forSelectionType: String.self) { _ in }
        .modifier(HubListHover(model: model))
        .modifier(HubScroll(hub: hub))
        .background { HubListOutline(hub: hub, isQuiet: hub.tab == .settings) }
        .overlay {
            if hub.isEmpty, hub.elsewhere == nil {
                Text(hub.search.isSearching ? "No results" : "No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func rows(of group: HubGroup) -> some View {
        let hub = model.hub
        return Group {
            if group.state == .empty {
                StoreEmpty(model: model)
                    .selectionDisabled()
            } else if let state = group.state {
                HubStoreState(state: state)
                    .selectionDisabled()
            }
            ForEach(group.items) { item in
                HubRow(model: model, item: item)
                    .tag(item.id)
                    .listRowBackground(hub.tab == .settings && hub.selection.chosen.contains(item.id) ? HubQuietSelection() : nil)
            }
            if let showAll = group.showAll {
                Button { model.showAll(in: group.id) } label: {
                    Text(showAll)
                        .foregroundStyle(SpotTheme.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .selectionDisabled()
            }
        }
    }
}
