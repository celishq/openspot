import AppKit
import OpenspotCore
import SwiftUI

struct LibraryView: View {
    let model: SpotsModel
    @Environment(\.spotDrawsGlass) private var drawsGlass
    @FocusState private var isSearching: Bool

    var body: some View {
        let library = model.library
        let split = library.split
        NavigationSplitView(columnVisibility: Binding(get: { library.isListShown ? .all : .detailOnly }, set: { [model] in model.showList($0 != .detailOnly) })) {
            LibraryFilled(model: model, content: LibraryListColumn(model: model, drawsGlass: drawsGlass))
                .searchable(text: Binding(get: { library.query }, set: { model.searchLibrary($0) }), placement: .sidebar)
                .searchFocused($isSearching)
                .onChange(of: library.searchFocus) { isSearching = true }
                .toolbar { LibraryToolbar(model: model, column: .list) }
                .toolbar(removing: .sidebarToggle)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(list: $0) }
                .navigationSplitViewColumnWidth(min: LibraryColumns.listWidths.lowerBound, ideal: split.list, max: LibraryColumns.listWidths.upperBound)
        } detail: {
            LibraryFilled(model: model, content: LibraryDetails(model: model, drawsGlass: drawsGlass))
                .navigationSplitViewColumnWidth(min: LibraryColumns.detailsWidths.lowerBound, ideal: split.details, max: LibraryColumns.detailsWidths.upperBound)
                .toolbar { LibraryToolbar(model: model, column: .details) }
        }
        .inspector(isPresented: Binding(get: { library.isPaneShown }, set: { [model] in model.showPane($0) })) {
            VStack(spacing: 0) {
                LibraryFilled(model: model, content: LibraryPaneTools(model: model))
                LibraryCanvasView(model: model, drawsGlass: drawsGlass)
                LibraryFilled(model: model, content: LibraryZoomBar(model: model))
            }
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(pane: $0) }
            .toolbar { LibraryToolbar(model: model, column: .pane) }
            .inspectorColumnWidth(min: LibraryColumns.paneWidths.lowerBound, ideal: split.pane, max: LibraryColumns.paneWidths.upperBound)
        }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model] rect in
            model.library.keep(bounds: rect)
        }
        .background {
            Button("Find") { isSearching = true }
                .keyboardShortcut("f", modifiers: .command)
                .hidden()
        }
        .navigationTitle(library.title)
        .environment(\.spotDrawsGlass, false)
        .overlay {
            GeometryReader { box in
                LibraryHideDrop(model: model, size: box.size)
                LibraryDropCover(model: model, size: box.size)
            }
        }
        .onDrop(of: [.fileURL], delegate: LibrarySpotDrop(model: model))
        .overlay(alignment: .topLeading) { LibraryLayers(model: model) }
        .sheet(isPresented: Binding(get: { library.session.signers != nil }, set: { [model] in if !$0 { model.closeSigners() } })) {
            LibrarySigners(model: model)
        }
        .id(SpotLoadedTheme.shared.layout)
    }
}
