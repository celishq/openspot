import AppKit
import OpenspotCore
import SwiftUI

struct LibraryList: View {
    let model: SpotsModel
    @State private var hovered: String?

    var body: some View {
        let library = model.library
        List(selection: Binding(get: { library.chosen }, set: { model.choose($0, isKey: NSApp.currentEvent?.type == .keyDown) })) {
            ForEach(library.groups) { group in
                if group.title.isEmpty {
                    rows(of: group)
                } else {
                    Section(isExpanded: Binding(get: { !group.isFolded }, set: { if $0 == group.isFolded { model.fold(group.id) } })) {
                        rows(of: group)
                    } header: {
                        LibrarySectionTitle(group: group, model: model, folds: false)
                            .padding(.trailing, SpotTokens.libraryHeadCountInset)
                    }
                }
            }
            if let elsewhere = library.elsewhere {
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
        .modifier(LibraryScroll(library: library))
        .onContinuousHover(coordinateSpace: .global) { phase in
            let id: String? = if case .active(let point) = phase { model.libraryRow(atWindow: point) } else { nil }
            if id != hovered { hovered = id }
        }
        .task(id: hovered) {
            guard let hovered, (try? await Task.sleep(for: SpotTokens.storeFetchRest)) != nil else { return }
            model.fetchStoreSpot(hovered)
        }
        .overlay {
            if library.isEmpty, library.elsewhere == nil {
                Text(library.isSearching ? "No results" : "No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func rows(of group: LibraryGroup) -> some View {
        Group {
            if group.state == .empty {
                StoreEmpty(model: model)
                    .selectionDisabled()
            } else if let state = group.state {
                LibraryStoreState(state: state)
                    .selectionDisabled()
            }
            ForEach(group.items) { item in
                LibraryRow(model: model, item: item)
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
