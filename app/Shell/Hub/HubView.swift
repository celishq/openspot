import AppKit
import OpenspotCore
import SwiftUI

struct HubView: View {
    let model: SpotsModel
    @Environment(\.spotMaterial) private var material

    var body: some View {
        let hub = model.hub
        let split = hub.split
        NavigationSplitView(columnVisibility: Binding(get: { hub.isListShown ? .all : .detailOnly }, set: { [model] in model.showList($0 != .detailOnly) })) {
            HubFilled(model: model, content: HubListColumn(model: model))
                .toolbar { HubListToolbar(model: model) }
                .toolbar(removing: .sidebarToggle)
                .environment(\.spotMaterial, material)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(list: $0) }
                .navigationSplitViewColumnWidth(min: HubColumns.listWidths.lowerBound, ideal: split.list, max: HubColumns.listWidths.upperBound)
        } detail: {
            HubFilled(model: model, content: HubDetails(model: model))
                .navigationSplitViewColumnWidth(min: HubColumns.detailsWidths.lowerBound, ideal: split.details, max: HubColumns.detailsWidths.upperBound)
                .toolbar { HubDetailsToolbar(model: model) }
                .environment(\.spotMaterial, material)
        }
        .inspector(isPresented: Binding(get: { hub.isPaneShown }, set: { [model] in model.showPane($0) })) {
            VStack(spacing: 0) {
                HubCanvasView(model: model)
                HubPaneBar(model: model)
            }
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(pane: $0) }
                .toolbar { HubPaneToolbar(model: model) }
                .environment(\.spotMaterial, material)
                .inspectorColumnWidth(min: HubColumns.paneWidths.lowerBound, ideal: split.pane, max: HubColumns.paneWidths.upperBound)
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
        .environment(\.spotMaterial, .flat)
        .overlay {
            GeometryReader { box in
                HubHideDrop(model: model, size: box.size)
                HubDropCover(model: model, size: box.size)
            }
        }
        .onDrop(of: [.fileURL], delegate: HubSpotDrop(model: model))
        .overlay(alignment: .topLeading) { HubLayers(model: model) }
        .sheet(item: Binding(get: { [model] in model.hub.session.signedPage }, set: { [model] in if $0 == nil { model.closeSignedHistory() } })) { page in
            SignedHistorySheet(model: model, history: page.history)
        }
        .id(SpotLoadedTheme.shared.layout)
    }
}
