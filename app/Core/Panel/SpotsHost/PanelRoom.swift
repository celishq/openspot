import Foundation

@MainActor
public protocol PanelRoom: AnyObject {
    func layOut(_ layout: Theme.Layout)
    func widen()
    func showHub(_ isShown: Bool)
    func dock(at pane: DockFrame)
    func stow(_ isStowed: Bool)
    func undock()
    func fly(isOpen: Bool, landed: @escaping @MainActor () -> Void)
    func focusHub()
    func resetPlace()
    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool
    func reach(_ rect: CGRect?)
}

extension PanelRoom {
    public func showHub(_ isShown: Bool) {}

    public func dock(at pane: DockFrame) {}

    public func stow(_ isStowed: Bool) {}

    public func undock() {}

    public func fly(isOpen: Bool, landed: @escaping @MainActor () -> Void) {
        landed()
    }

    public func focusHub() {}

    public func resetPlace() {}
}
