import CoreGraphics
import Foundation

@MainActor
public protocol PanelRoom: AnyObject {
    func layOut(_ layout: Theme.Layout)
    func widen()
    func showHub(_ isShown: Bool)
    func standAside(_ isAside: Bool)
    func drawPaneStill()
    func finishPaneStill()
    func resetPlace()
    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool
    func reach(_ rect: CGRect?)
}

extension PanelRoom {
    public func showHub(_ isShown: Bool) {}

    public func standAside(_ isAside: Bool) {}

    public func drawPaneStill() {}

    public func finishPaneStill() {}

    public func resetPlace() {}
}
