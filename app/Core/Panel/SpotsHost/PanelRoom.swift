import Foundation

@MainActor
public protocol PanelRoom: AnyObject {
    func layOut(_ layout: Theme.Layout)
    func widen()
    func showLibrary(_ isShown: Bool)
    func dock(at pane: DockFrame)
    func stow(_ isStowed: Bool, fading: Bool)
    func undock()
    func focusLibrary()
    func resetPlace()
    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool
    func reach(_ rect: CGRect?)
}

extension PanelRoom {
    public func showLibrary(_ isShown: Bool) {}

    public func dock(at pane: DockFrame) {}

    public func stow(_ isStowed: Bool, fading: Bool) {}

    public func undock() {}

    public func focusLibrary() {}

    public func resetPlace() {}
}
