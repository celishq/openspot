import SwiftUI
import OpenspotCore
import UniformTypeIdentifiers

struct SpotsView: View {
    let model: SpotsModel
    var drawsMenu = true
    var isLibrary = false
    @Environment(\.spotMoves) private var moves
    @Environment(\.lookIncoming) private var incoming
    @State private var fade = SpotScrollFade()
    @State private var scroll = ScrollPosition()
    @State private var dropTarget: String?

    private var sheetID: String? {
        model.transition.id
    }

    private var sheetOpen: Bool {
        model.transition.isOpen
    }

    fileprivate static var panelBottom: CGFloat { SpotTokens.halo + SpotTokens.hintBlock }

    var body: some View {
        let card = SpotSheetCard.of(sheetID, in: model).flatMap { $0.isSeen(scrollOffset: model.cardScroll, panelHeight: panelHeight) ? $0 : nil }
        let frame = card?.frame(scrollOffset: model.cardScroll)
        let motion = SheetMotion(morph: morph(of: card, at: frame), progress: sheetOpen ? 1 : 0)
        ZStack(alignment: .topLeading) {
            SpotSkinPanelStickers(depth: .behind, isHidden: coversPanel)
                .modifier(SpotShownFade(isShown: model.isShown))
            ScrollView(showsIndicators: false) {
                SpotPanelView(
                    model: model,
                    isSheetOpen: sheetOpen,
                    openID: card?.id,
                    push: push(from: card),
                    dropTarget: $dropTarget
                )
                    .offset(y: panelPush)
                    .modifier(PanelUnderField(room: model.roomAboveCards))
                    .padding(.horizontal, SpotTokens.halo)
                    .padding(.top, SpotTokens.panelTop)
                    .padding(.bottom, Self.panelBottom)
                    .background { WindowDragArea(isOn: !model.isArranging) }
            }
            .scrollDisabled(model.isPanelFixed)
            .scrollPosition($scroll)
            .modifier(PanelSelectionFollow(model: model, scroll: $scroll))
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y }, action: { _, offset in
                model.panelScrolled(to: offset)
            })
            .modifier(SpotScrollEdgeTracker(edges: Binding(get: { fade.edges }, set: { fade.edges = $0 })))
            .modifier(PanelFadeMask(fade: fade, height: cardHeight, start: model.fieldRect.maxY))
            .fade(coversPanel ? 0 : 1) { SheetMorph.sheetOpacity(at: $0) }
            .modifier(WindowSpan(panel: model.panel))
            SpotHintLine(model: model, surfaceIsOut: surfaceIsOut, motion: motion)
                .modifier(SpotShownFade(isShown: model.isShown))
                .id(model.panel.columns)
            field(card: card, motion: motion, isGlass: true)
            SpotSkinPanelStickers(depth: .front, isHidden: coversPanel)
                .modifier(SpotShownFade(isShown: model.isShown))
            SpotFlowEdges(model: model, rect: sheetRect, isOn: sheetOpen && sheetID != nil)
            if let entry = model.sheetEntry(sheetID) {
                SpotSheetLayer(
                    model: model,
                    entry: entry,
                    card: card,
                    frame: frame,
                    sheetRect: sheetRect,
                    isOpen: sheetOpen,
                    fade: fade,
                    fadeHeight: cardHeight,
                    showsField: showsSearchField && fieldIsInSheet
                )
                .id(model.panel.columns)
            }
            field(card: card, motion: motion, isGlass: false)
            if model.isMenuOpen {
                Color.clear
                    .contentShape(Rectangle())
                    .modifier(WindowSpan(panel: model.panel))
                    .onTapGesture { model.leaveMenu() }
            }
        }
        .onDrop(of: [.fileURL], delegate: SpotAddDrop(model: model, incoming: incoming))
        .contentShape(Rectangle().inset(by: model.isHubOpen ? SpotTokens.halo - SpotTokens.cornerMark : 0))
        .coordinateSpace(.spotWindow)
        .allowsHitTesting(!model.transition.isMoving)
        .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
        .overlayPreferenceValue(SpotMenuAnchor.self, alignment: .topLeading) { item in
            if drawsMenu {
                SpotMenuLayer(model: model, item: item, fieldIsInSheet: fieldIsInSheet)
            }
            SpotMenuDemoLayer(model: model)
            SpotPlaceDemoLayer(model: model)
            SpotPeekLayer(model: model, item: item)
        }
        .background(alignment: .topLeading) { SpotBackdrop(model: model, motion: motion) }
        .environment(\.spotIsShown, isLibrary ? model.isShown || model.isPaneLive : model.isShown && !model.isHubOpen)
        .environment(\.spotMoves, moves && (!isLibrary || model.isPaneLive))
        .environment(\.spotViewPlace, SpotViewPlace(model: model))
        .environment(\.spotPanel, model.panel)
        .onChange(of: model.isShown) { _, isShown in
            if !isShown { dropTarget = nil }
        }
    }

    private func field(card: SpotSheetCard?, motion: SheetMotion, isGlass: Bool) -> some View {
        SpotFieldView(
            model: model,
            isOpen: sheetOpen,
            isInSheet: fieldIsInSheet,
            isInstall: isInstall,
            showsField: showsSearchField,
            surfaceIsOut: surfaceIsOut,
            sheet: fieldSheet(on: card, motion: motion),
            isGlass: isGlass
        )
        .modifier(FlowFieldHide(model: model, isInSheet: fieldIsInSheet))
        .id(model.panel.columns)
    }

    private func fieldSheet(on card: SpotSheetCard?, motion: SheetMotion) -> (morph: SheetMorph, cardRadius: CGFloat)? {
        guard !isInstall, let morph = motion.morph else { return nil }
        return (morph, SurfaceEdge(card: card?.placement.size ?? .strip).radius)
    }

    private func morph(of card: SpotSheetCard?, at frame: CGRect?) -> SheetMorph? {
        guard sheetID != nil else { return nil }
        guard card != nil, let frame else { return SheetMorph(card: model.fieldRect, sheet: sheetRect, source: .field) }
        return SheetMorph(card: frame, sheet: sheetRect)
    }

    private func push(from card: SpotSheetCard?) -> SheetPush? {
        guard sheetID != nil, !isInstall else { return nil }
        let origin = model.panelOrigin(scrollOffset: model.cardScroll)
        let panel = SpotTokens.windowFrame
        let window = CGRect(x: panel.minX - origin.x, y: SpotTokens.halo - origin.y, width: panel.width, height: panel.height - SpotTokens.halo)
        return SheetPush(open: card?.placement, sheet: sheetRect.offsetBy(dx: -origin.x, dy: -origin.y), window: window, foot: model.pushFoot.moved(by: -SpotTokens.halo - origin.y))
    }

    private var sheetRect: CGRect {
        model.formRect ?? rect(of: sheetID)
    }

    private func rect(of id: String?) -> CGRect {
        model.runsByID[id ?? ""]?.sheetRect ?? SpotTokens.sheetRect()
    }

    private var panelPush: CGFloat {
        coversPanel ? sheetRect.maxY - SpotFieldView.rect.maxY : 0
    }

    private var surfaceIsOut: Bool {
        sheetOpen || (model.incomingDrop.showsField && !(model.transition.phase == .closing && isInstall))
    }

    private var isInstall: Bool {
        sheetID != nil && sheetID == model.fieldSheet
    }

    private var fieldIsInSheet: Bool {
        sheetOpen && !isInstall
    }

    private var panelHeight: CGFloat {
        model.panelHeight
    }

    private var cardHeight: CGFloat {
        max(panelHeight, menuHeight)
    }

    private var menuHeight: CGFloat {
        model.menuFrame.map { $0.rect.maxY + SpotTokens.halo + SpotTokens.hintBlock } ?? 0
    }

    private var coversPanel: Bool {
        sheetOpen && isInstall
    }

    private var showsSearchField: Bool {
        guard !coversPanel else { return false }
        if model.formRect != nil { return model.formHasChoices }
        guard sheetOpen else { return true }
        return model.runsByID[sheetID ?? ""]?.showsField ?? true
    }
}

private struct FlowFieldHide: ViewModifier {
    let model: SpotsModel
    let isInSheet: Bool

    func body(content: Content) -> some View {
        content.spotShown(!(isInSheet && model.flowEdges.coming != nil))
    }
}

private struct PanelFadeMask: ViewModifier {
    let fade: SpotScrollFade
    let height: CGFloat
    let start: CGFloat

    func body(content: Content) -> some View {
        content.mask(fade.edges.gradient(height: height, start: start))
    }
}

private struct PanelUnderField: ViewModifier {
    let room: CGFloat

    func body(content: Content) -> some View {
        content
            .offset(y: room)
            .animation(nil) { $0.padding(.bottom, room) }
    }
}

private struct PanelSelectionFollow: ViewModifier {
    let model: SpotsModel
    @Binding var scroll: ScrollPosition

    func body(content: Content) -> some View {
        content.onChange(of: model.selection.card) { show() }
    }

    private func show() {
        let placements = model.placements
        guard model.openSheetID == nil, model.drag == nil, let spot = placements.first(where: { $0.index == model.selection.card }) else { return }
        let top = model.panelTop + spot.rect.minY
        let window = ScrollWindow(
            top: model.fieldRect.maxY + SpotTokens.scrollFadeLength,
            bottom: SpotTokens.windowHeight - SpotsView.panelBottom - SpotTokens.scrollFadeLength,
            viewHeight: SpotTokens.windowHeight,
            contentHeight: model.panelTop + SpotPlacement.height(of: model.placements) + SpotsView.panelBottom
        )
        let offset = window.offset(showing: top...(top + SpotTokens.height(rows: spot.size.rows)), from: model.panelScroll)
        guard offset != model.panelScroll else { return }
        withAnimation(SpotMotion.move) { scroll.scrollTo(y: offset) }
    }
}
