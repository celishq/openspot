import Foundation

@MainActor
public protocol PanelPresence: AnyObject {
    func dismiss()
    func show()
    func present()
    func takeFocus()
    func stepAside(_ isAside: Bool)
}
