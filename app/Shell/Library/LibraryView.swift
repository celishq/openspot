import AppKit
import OpenspotCore
import SwiftUI

struct LibraryView: View {
    let model: SpotsModel
    @State var wallpaper: CGImage?
    @Environment(\.spotDrawsGlass) private var drawsGlass

    init(model: SpotsModel, wallpaper: CGImage? = nil) {
        self.model = model
        _wallpaper = State(initialValue: wallpaper)
    }

    var body: some View {
        let manage = model.manage
        let columns = manage.columns
        NavigationSplitView {
            ManageSidebar(model: model)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(sidebar: $0) }
                .navigationSplitViewColumnWidth(min: SpotTokens.manageSidebarMin, ideal: columns.sidebar, max: SpotTokens.manageSidebarMax)
        } content: {
            ManageView(model: model, drawsGlass: drawsGlass)
                .toolbar { ManageViewToolbar(model: model, title: title, subtitle: subtitle) }
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(list: $0) }
                .navigationSplitViewColumnWidth(min: SpotTokens.manageContentMin, ideal: columns.list(in: SpotTokens.libraryWindowSize.width))
        } detail: {
            ManageInspector(model: model, drawsGlass: drawsGlass)
                .frame(minWidth: SpotTokens.manageInspector)
                .toolbar {
                    if !manage.isPaneShown {
                        ToolbarSpacer(.flexible)
                        ToolbarItem { LibraryPaneToggle(model: model) }
                    }
                }
        }
        .inspector(isPresented: Binding(get: { manage.isPaneShown }, set: { if $0 != manage.isPaneShown { model.togglePane() } })) {
            pane
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(pane: $0) }
                .toolbar {
                    if manage.isPaneShown {
                        ToolbarItem(placement: .primaryAction) { LibraryPaneToggle(model: model) }
                    }
                }
                .inspectorColumnWidth(min: SpotTokens.libraryPaneWidth, ideal: manage.paneWidth, max: SpotTokens.libraryPaneMax)
        }
        .toolbar { ManageToolbar(model: model) }
        .navigationTitle(title)
        .searchable(text: Binding(get: { manage.query }, set: { model.searchManage($0) }), placement: .toolbar)
        .environment(\.spotDrawsGlass, false)
        .overlay(alignment: .topLeading) { LibraryLayers(model: model) }
        .id(SpotLoadedTheme.shared.layout)
        .task {
            guard wallpaper == nil, let screen = NSScreen.main else { return }
            wallpaper = await DesktopPicture.blurred(for: screen)
        }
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
        .background { LibraryPaneGround(wallpaper: wallpaper).ignoresSafeArea() }
    }

    private var subtitle: String {
        let count = model.manage.choice.count
        return count > 1 ? "\(count) selected" : ""
    }

    private var title: String {
        let manage = model.manage
        if manage.isSearching { return "Results" }
        if manage.opened != nil, let item = manage.pickedItem { return item.title }
        return manage.place.title
    }
}

private struct LibraryPaneGround: View {
    let wallpaper: CGImage?

    var body: some View {
        ZStack {
            SpotTheme.arrangeCover
            if let wallpaper {
                Color.clear
                    .overlay { Image(decorative: wallpaper, scale: 1).resizable().scaledToFill() }
                    .clipped()
            }
        }
        .allowsHitTesting(false)
    }
}
