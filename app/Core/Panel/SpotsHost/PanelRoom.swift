import Foundation

@MainActor
public protocol PanelRoom: AnyObject {
    func layOut(_ layout: Theme.Layout)
    func widen()
    func arrange(_ isOn: Bool)
    func fly(to pane: CGRect)
    func dock(at place: LibraryPlace)
    func undock(toward pane: CGRect?)
    func land()
    func focusLibrary()
    func resetPlace()
    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool
    func reach(_ rect: CGRect?)
}

extension PanelRoom {
    public func arrange(_ isOn: Bool) {}

    public func fly(to pane: CGRect) {}

    public func dock(at place: LibraryPlace) {}

    public func undock(toward pane: CGRect?) {}

    public func land() {}

    public func focusLibrary() {}

    public func resetPlace() {}
}
