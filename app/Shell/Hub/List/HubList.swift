import AppKit
import OpenspotCore
import SwiftUI

struct HubList: View {
    let model: SpotsModel
    @State private var hovered: String?

    var body: some View {
        let hub = model.hub
        List(selection: Binding(get: { hub.chosen }, set: { model.choose($0, isKey: NSApp.currentEvent?.type == .keyDown) })) {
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
        .contextMenu(forSelectionType: String.self) { _ in }
        .modifier(HubScroll(hub: hub))
        .background { HubListOutline(hub: hub) }
        .onContinuousHover(coordinateSpace: .global) { phase in
            let id: String? = if case .active(let point) = phase { model.hubRow(atWindow: point) } else { nil }
            if id != hovered { hovered = id }
        }
        .task(id: hovered) {
            guard let hovered, (try? await Task.sleep(for: SpotTokens.storeFetchRest)) != nil else { return }
            model.fetchStoreSpot(hovered)
        }
        .overlay {
            if hub.isEmpty, hub.elsewhere == nil {
                Text(hub.isSearching ? "No results" : "No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func rows(of group: HubGroup) -> some View {
        Group {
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
