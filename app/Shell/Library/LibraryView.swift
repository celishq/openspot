import AppKit
import OpenspotCore
import SwiftUI

struct LibraryView: View {
    let model: SpotsModel
    @Environment(\.spotDrawsGlass) private var drawsGlass
    @FocusState private var isSearching: Bool

    var body: some View {
        let manage = model.manage
        let columns = manage.columns
        NavigationSplitView(columnVisibility: Binding(get: { manage.isListShown ? .all : .detailOnly }, set: { [model] in model.showList($0 != .detailOnly) })) {
            ManageView(model: model, drawsGlass: drawsGlass)
                .searchable(text: Binding(get: { manage.query }, set: { model.searchManage($0) }), placement: .sidebar)
                .searchFocused($isSearching)
                .onChange(of: manage.searchFocus) { isSearching = true }
                .toolbar {
                    ManageTabToolbar(model: model)
                    ManageViewToolbar(model: model)
                }
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(list: $0) }
                .navigationSplitViewColumnWidth(min: SpotTokens.manageContentMin, ideal: columns.list(in: SpotTokens.libraryWindowSize.width), max: SpotTokens.manageContentMax)
        } detail: {
            ManageInspector(model: model, drawsGlass: drawsGlass)
                .navigationSplitViewColumnWidth(min: SpotTokens.manageInspector, ideal: columns.inspector(in: SpotTokens.libraryWindowSize.width), max: SpotTokens.manageInspectorMax)
                .toolbar { ManageTrailToolbar(model: model) }
        }
        .inspector(isPresented: Binding(get: { manage.isPaneShown }, set: { [model] in model.showPane($0) })) {
            pane
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(pane: $0) }
                .toolbar { LibraryPaneTools(model: model) }
                .inspectorColumnWidth(min: SpotTokens.libraryPaneWidth, ideal: manage.paneWidth, max: SpotTokens.libraryPaneMax)
        }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model] rect in
            model.manage.keep(bounds: rect)
        }
        .background {
            Button("Find") { isSearching = true }
                .keyboardShortcut("f", modifiers: .command)
                .hidden()
        }
        .navigationTitle(title)
        .environment(\.spotDrawsGlass, false)
        .overlay {
            GeometryReader { box in
                ManageHideDrop(manage: manage, size: box.size)
                LibraryDropCover(model: model, size: box.size)
            }
        }
        .onDrop(of: [.fileURL], delegate: LibrarySpotDrop(model: model))
        .overlay(alignment: .topLeading) { LibraryLayers(model: model) }
        .sheet(isPresented: Binding(get: { manage.signers != nil }, set: { [model] in if !$0 { model.closeSigners() } })) {
            ManageSigners(model: model)
        }
        .id(SpotLoadedTheme.shared.layout)
    }

    private var pane: some View {
        let size = SpotTokens.libraryPanelSize
        return ScrollView {
            ZStack {
                SpotsView(model: model, drawsMenu: false)
                    .environment(\.spotDrawsGlass, drawsGlass)
                    .animation(nil) { $0.spotShown(model.isPanelInLibrary) }
            }
            .frame(width: size.width, height: size.height)
            .onGeometryChange(for: CGPoint.self, of: { $0.frame(in: .global).origin }) { [model] corner in
                model.manage.keep(panelOrigin: CGPoint(x: corner.x - SpotTokens.halo, y: corner.y - SpotTokens.halo))
            }
            .padding(SpotTokens.manageMargin)
            .frame(maxWidth: .infinity)
        }
    }

    private var title: String {
        let manage = model.manage
        if manage.isSearching { return "Results" }
        if manage.opened != nil, let item = manage.pickedItem { return item.title }
        return "Library"
    }
}
