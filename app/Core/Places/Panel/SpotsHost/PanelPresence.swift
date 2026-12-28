import Foundation

@MainActor
public protocol PanelPresence: AnyObject {
    func dismiss(returnsFocus: Bool)
    func show()
    func present()
    func takeFocus()
}

extension PanelPresence {
    public func dismiss() {
        dismiss(returnsFocus: true)
    }
}
