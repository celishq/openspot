import AppKit
import OpenspotCore
import SwiftUI

struct HubView: View {
    let model: SpotsModel
    @State private var heldLayout: Int?
    @Environment(\.spotDrawsGlass) private var drawsGlass

    var body: some View {
        let hub = model.hub
        let split = hub.split
        NavigationSplitView(columnVisibility: Binding(get: { hub.isListShown ? .all : .detailOnly }, set: { [model] in model.showList($0 != .detailOnly) })) {
            HubFilled(model: model, content: HubListColumn(model: model))
                .toolbar { HubListToolbar(model: model) }
                .toolbar(removing: .sidebarToggle)
                .environment(\.spotDrawsGlass, drawsGlass)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(list: $0) }
                .navigationSplitViewColumnWidth(min: HubColumns.listWidths.lowerBound, ideal: split.list, max: HubColumns.listWidths.upperBound)
        } detail: {
            HubFilled(model: model, content: HubDetails(model: model))
                .toolbar { HubDetailsToolbar(model: model) }
                .environment(\.spotDrawsGlass, drawsGlass)
                .inspector(isPresented: Binding(get: { hub.isPaneShown }, set: { [model] in model.showPane($0) })) {
                    VStack(spacing: 0) {
                        HubCanvasView(model: model, drawsGlass: drawsGlass)
                        HubPaneBar(model: model)
                    }
                    .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(pane: $0) }
                    .toolbar { HubPaneToolbar(model: model) }
                    .environment(\.spotDrawsGlass, drawsGlass)
                    .inspectorColumnWidth(min: HubColumns.paneWidths.lowerBound, ideal: split.pane, max: HubColumns.paneWidths.upperBound)
                }
                .navigationSplitViewColumnWidth(min: HubColumns.detailsWidths.lowerBound + hub.shownColumns.shownPane, ideal: split.details + hub.shownColumns.shownPane, max: HubColumns.detailsWidths.upperBound + HubColumns.paneWidths.upperBound)
        }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model] rect in
            model.hub.keep(bounds: rect)
        }
        .background {
            Button("Find") { model.findInHub() }
                .keyboardShortcut("f", modifiers: .command)
                .hidden()
        }
        .navigationTitle(hub.shownTitle)
        .environment(\.spotDrawsGlass, false)
        .overlay {
            GeometryReader { box in
                HubHideDrop(model: model, size: box.size)
                HubDropCover(model: model, size: box.size)
            }
        }
        .onDrop(of: [.fileURL], delegate: HubSpotDrop(model: model))
        .overlay(alignment: .topLeading) { HubLayers(model: model) }
        .sheet(isPresented: Binding(get: { hub.session.signers != nil }, set: { [model] in if !$0 { model.closeSigners() } })) {
            HubSigners(model: model)
        }
        .id(heldLayout ?? SpotLoadedTheme.shared.layout)
        .onChange(of: model.isLookShown, initial: true) { _, isShown in
            heldLayout = isShown ? SpotLoadedTheme.shared.layout : nil
        }
    }
}
