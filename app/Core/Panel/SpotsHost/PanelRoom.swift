import Foundation

@MainActor
public protocol PanelRoom: AnyObject {
    func layOut(_ layout: Theme.Layout)
    func widen()
    func arrange(_ isOn: Bool)
    func dock(_ isDocked: Bool)
    func land()
    func focusLibrary()
    func resetPlace()
    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool
    func reach(_ rect: CGRect?)
}

extension PanelRoom {
    public func arrange(_ isOn: Bool) {}

    public func dock(_ isDocked: Bool) {}

    public func land() {}

    public func focusLibrary() {}

    public func resetPlace() {}
}
