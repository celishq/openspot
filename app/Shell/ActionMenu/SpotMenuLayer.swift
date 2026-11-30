import OpenspotCore
import SwiftUI

struct SpotMenuLayer: View {
    let model: SpotsModel
    let item: SpotMenuAnchor.Item?
    let fieldIsInSheet: Bool

    var body: some View {
        GeometryReader { proxy in
            if let session = model.menuSession {
                let menu = session.menu
                let rect = model.menuCard ?? item.map { proxy[$0.bounds] } ?? SpotFieldView.rect
                let isClosing = session.phase == .closing
                let resting = ActionMenuFrame(item: rect, menu: menu, bounds: bounds)
                let frame = isClosing ? model.menuFrame ?? resting : resting
                let shown = frame.rect(of: menu)
                let isGrown = session.isGrown
                let scale = isGrown ? 1 : MotionTokens.menuStartScale
                let corner = UnitPoint(x: frame.side == .left ? 0 : 1, y: frame.stillEdge == .top ? 0 : 1)
                ZStack(alignment: .topLeading) {
                    SpotSurface(rect: Self.rect(shown, scaledBy: scale, from: corner), radius: SpotActionMenuView.radius * scale, glass: isGrown ? 1 : 0)
                    SpotActionMenuView(menu: menu, frame: frame, isSettled: session.phase == .settled, act: { model.act(of: $0) }, onPress: { model.pressMenu(row: $0) }, onPoint: { model.point(at: .menuRow($0)) }, onSearch: { model.searchMenu($0) }, onMove: { model.moveMenuRow($0, to: $1) }, onHead: { model.pressMenuHead() }, selection: { model.menuSession?.menu.selected ?? 0 })
                        .equatable()
                        .scaleEffect(scale, anchor: corner)
                        .opacity(isGrown ? 1 : MotionTokens.hiddenOpacity)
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
        ActionMenuFrame.bounds(under: fieldIsInSheet ? SpotTokens.halo + model.openTop.fieldY + SpotTokens.partFieldRoom : SpotTokens.gridTop, in: SpotTokens.panelFrame)
    }

    private static func rect(_ rect: CGRect, scaledBy scale: CGFloat, from corner: UnitPoint) -> CGRect {
        let size = CGSize(width: rect.width * scale, height: rect.height * scale)
        return CGRect(x: rect.minX + (rect.width - size.width) * corner.x, y: rect.minY + (rect.height - size.height) * corner.y, width: size.width, height: size.height)
    }
}
