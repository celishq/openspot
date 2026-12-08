import AppKit
import OpenspotCore
import SwiftUI

struct LibraryView: View {
    let model: SpotsModel
    @State var wallpaper: CGImage?
    @State private var panelOrigin = CGPoint.zero
    @State private var columns: LibraryColumns
    @Environment(\.spotDrawsGlass) private var drawsGlass

    init(model: SpotsModel, wallpaper: CGImage? = nil) {
        self.model = model
        _wallpaper = State(initialValue: wallpaper)
        _columns = State(initialValue: model.manage.columns)
    }

    var body: some View {
        let manage = model.manage
        NavigationSplitView {
            ManageSidebar(model: model)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(sidebar: $0) }
                .navigationSplitViewColumnWidth(min: SpotTokens.manageSidebarMin, ideal: columns.sidebar, max: SpotTokens.manageSidebarMax)
        } content: {
            ManageView(model: model, drawsGlass: drawsGlass)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(list: $0) }
                .navigationSplitViewColumnWidth(min: SpotTokens.manageContentMin, ideal: columns.list(in: SpotTokens.libraryWindowSize.width))
        } detail: {
            ManageInspector(model: model, drawsGlass: drawsGlass)
                .frame(minWidth: SpotTokens.manageInspector)
        }
        .inspector(isPresented: Binding(get: { manage.isPaneShown }, set: { if $0 != manage.isPaneShown { model.togglePane() } })) {
            pane
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [model] in model.keepColumns(pane: $0) }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) { LibraryPaneToggle(model: model) }
                }
                .inspectorColumnWidth(min: SpotTokens.libraryPaneWidth, ideal: columns.pane, max: SpotTokens.libraryPaneMax)
        }
        .toolbar { ManageToolbar(model: model) }
        .navigationTitle(title)
        .navigationSubtitle(manage.choice.count > 1 ? "\(manage.choice.count) selected" : "")
        .searchable(text: Binding(get: { manage.query }, set: { model.searchManage($0) }), placement: .toolbar)
        .environment(\.spotDrawsGlass, false)
        .overlay(alignment: .topLeading) { layers }
        .id(SpotLoadedTheme.shared.layout)
        .task {
            guard wallpaper == nil, let screen = NSScreen.main else { return }
            wallpaper = await DesktopPicture.blurred(for: screen)
        }
    }

    private var layers: some View {
        ZStack(alignment: .topLeading) {
            if model.isMenuOpen {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { model.leaveMenu() }
            }
            if model.isPanelInLibrary {
                SpotMenuLayer(model: model, item: nil, fieldIsInSheet: false)
                    .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
                    .offset(x: panelOrigin.x, y: panelOrigin.y)
                SpotCarriedCard(model: model, windowOrigin: panelOrigin)
                    .environment(\.spotIsShown, model.isShown)
                SpotTipView(model: model, windowOrigin: panelOrigin)
            }
            GeometryReader { box in
                SpotArrangePages(model: model, size: box.size)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea()
    }

    private var pane: some View {
        let size = SpotTokens.libraryPanelSize
        return ScrollView {
            ZStack {
                if model.isPanelInLibrary {
                    SpotsView(model: model, drawsMenu: false)
                        .environment(\.spotDrawsGlass, drawsGlass)
                }
            }
            .frame(width: size.width, height: size.height)
            .onGeometryChange(for: CGPoint.self, of: { $0.frame(in: .global).origin }) { [model] corner in
                let origin = CGPoint(x: corner.x - SpotTokens.halo, y: corner.y - SpotTokens.halo)
                model.manage.keep(panelOrigin: origin)
                panelOrigin = origin
            }
            .padding(SpotTokens.manageMargin)
            .frame(maxWidth: .infinity)
        }
        .background { LibraryPaneGround(wallpaper: wallpaper).ignoresSafeArea() }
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
