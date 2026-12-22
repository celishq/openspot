import CoreGraphics
import Foundation

@MainActor
public protocol PanelRoom: AnyObject {
    func layOut(_ layout: Theme.Layout)
    func widen()
    func bringFront(_ front: FrontSurface)
    func closeHubWindow()
    func resetPlace()
    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool
    func reach(_ rect: CGRect?)
}

extension PanelRoom {
    public func bringFront(_ front: FrontSurface) {}

    public func closeHubWindow() {}

    public func resetPlace() {}
}
