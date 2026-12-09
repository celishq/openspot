import Foundation

@MainActor
public protocol PanelRoom: AnyObject {
    func layOut(_ layout: Theme.Layout)
    func widen()
    func arrange(_ isOn: Bool)
    func fly(to pane: DockFrame)
    func stow(_ isStowed: Bool)
    func land()
    func focusLibrary()
    func resetPlace()
    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool
    func reach(_ rect: CGRect?)
}

extension PanelRoom {
    public func arrange(_ isOn: Bool) {}

    public func fly(to pane: DockFrame) {}

    public func stow(_ isStowed: Bool) {}

    public func land() {}

    public func focusLibrary() {}

    public func resetPlace() {}
}
