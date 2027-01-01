import OpenspotCore
import SwiftUI

struct SpotMenuLayer: View {
    let model: SpotsModel
    let item: SpotMenuAnchor.Item?
    let fieldIsInSheet: Bool
    var home = MenuHome.panel

    var body: some View {
        GeometryReader { proxy in
            if let session = model.menuSession, session.home(whileOpen: model.menuHome) == home {
                let menu = session.menu
                let rect = model.menuCard ?? item.map { proxy[$0.bounds] } ?? SpotFieldView.rect
                let isClosing = session.phase == .closing
                let resting = model.restingFrame(of: menu, item: rect, bounds: bounds)
                let frame = isClosing ? model.menuFrame ?? resting : resting
                let shown = frame.rect(of: menu)
                let isGrown = session.isGrown
                let scale = isGrown ? 1 : MotionTokens.menuStartScale
                let corner = UnitPoint(x: frame.side == .left ? 0 : 1, y: frame.stillEdge == .top ? 0 : 1)
                ZStack(alignment: .topLeading) {
                    SpotSurface(rect: Self.rect(shown, scaledBy: scale, from: corner), radius: SpotActionMenuView.radius * scale, glass: isGrown ? 1 : 0)
                    SpotActionMenuView(menu: menu, frame: frame, isSettled: session.phase == .settled, act: { model.act(of: $0) }, onPress: { model.pressMenu(row: $0) }, onPoint: { model.point(at: .menuRow($0)) }, onSearch: { model.searchMenu($0) }, onBack: { model.leaveNumber() }, onMove: { model.moveMenuRow($0, to: $1) }, selection: { model.menuSession?.menu.selected ?? 0 })
                        .equatable()
                        .scaleEffect(scale, anchor: corner)
                        .spotShown(isGrown)
                        .allowsHitTesting(isGrown)
                        .offset(x: shown.minX, y: shown.minY)
                }
                .allowsHitTesting(!isClosing)
                .transition(.opacity)
                .onChange(of: resting, initial: true) { model.placeMenu(resting) }
            }
        }
    }

    private var bounds: CGRect {
        ActionMenuFrame.bounds(under: fieldIsInSheet ? SpotTokens.halo + model.openTop.fieldY + SpotTokens.partFieldRoom : model.panelTop, in: window)
    }

    private var window: CGRect {
        let halo = 2 * SpotTokens.halo
        let scale = home == .hub ? model.hub.pane.scale : 1
        return CGRect(x: 0, y: 0, width: SpotTokens.windowWidth, height: max(SpotTokens.sevenRowHeight, (model.panelHeight.content - halo) * scale + halo))
    }

    static func rect(_ rect: CGRect, scaledBy scale: CGFloat, from corner: UnitPoint) -> CGRect {
        let size = CGSize(width: rect.width * scale, height: rect.height * scale)
        return CGRect(x: rect.minX + (rect.width - size.width) * corner.x, y: rect.minY + (rect.height - size.height) * corner.y, width: size.width, height: size.height)
    }
}
