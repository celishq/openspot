import CoreGraphics

extension SpotsModel {
    func inPanel(_ point: CGPoint) -> CGPoint {
        let origin = panelOrigin(scrollOffset: panelScroll)
        return CGPoint(x: point.x - origin.x, y: point.y - origin.y)
    }

    func inWindow(_ point: CGPoint) -> CGPoint {
        let origin = panelOrigin(scrollOffset: panelScroll)
        return CGPoint(x: point.x + origin.x, y: point.y + origin.y)
    }

    func inPane(_ card: CGRect) -> CGRect {
        let origin = panelOrigin(scrollOffset: panelScroll)
        let scale = CGAffineTransform(scaleX: hub.pane.scale, y: hub.pane.scale)
        return card.offsetBy(dx: origin.x, dy: origin.y).applying(scale)
    }
}
