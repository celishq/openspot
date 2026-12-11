import AppKit
import OpenspotCore
import SwiftUI

struct LibraryView: View {
    let model: SpotsModel
    @Environment(\.spotDrawsGlass) private var drawsGlass
    @FocusState private var isSearching: Bool

    var body: some View {
        let library = model.library
        let columns = library.columns
        let panes = LibraryColumns.paneWidths
        NavigationSplitView(columnVisibility: Binding(get: { library.isListShown ? .all : .detailOnly }, set: { [model] in model.showList($0 != .detailOnly) })) {
            LibraryFilled(model: model) { LibraryListColumn(model: model, drawsGlass: drawsGlass) }
                .searchable(text: Binding(get: { library.query }, set: { model.searchLibrary($0) }), placement: .sidebar)
                .searchFocused($isSearching)
                .onChange(of: library.searchFocus) { isSearching = true }
                .toolbar {
                    LibraryFilledTools(model: model) {
                        LibraryTabToolbar(model: model)
                        LibraryViewToolbar(model: model)
                    }
                }
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(list: $0) }
                .navigationSplitViewColumnWidth(min: SpotTokens.libraryContentMin, ideal: columns.list(in: SpotTokens.libraryWindowSize.width), max: SpotTokens.libraryContentMax)
        } detail: {
            LibraryFilled(model: model) { LibraryDetails(model: model, drawsGlass: drawsGlass) }
                .navigationSplitViewColumnWidth(min: SpotTokens.libraryDetails, ideal: columns.details(in: SpotTokens.libraryWindowSize.width), max: SpotTokens.libraryDetailsMax)
                .toolbar { LibraryFilledTools(model: model) { LibraryTrailToolbar(model: model) } }
        }
        .inspector(isPresented: Binding(get: { library.isPaneShown }, set: { [model] in model.showPane($0) })) {
            LibraryCanvasView(model: model, drawsGlass: drawsGlass)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(pane: $0) }
                .toolbar { LibraryFilledTools(model: model) { LibraryPaneTools(model: model) } }
                .inspectorColumnWidth(min: panes.lowerBound, ideal: library.paneWidth, max: panes.upperBound)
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
