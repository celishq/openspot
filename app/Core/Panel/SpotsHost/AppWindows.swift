import Foundation

@MainActor
public protocol AppWindows: AnyObject {
    func float(_ entry: SpotsModel.Entry, followsDrag: Bool)
    func hang(_ entry: SpotsModel.Entry)
    func land(_ id: String)
    func window(_ entry: SpotsModel.Entry)
    func focusWindow(_ id: String)
    func openStore(file: URL)
    func showSettings()
    func hideSettings()
    func alert(_ ask: AccessAlert)
    func toast(_ note: ToastNote, of spot: String)
    func chooseFiles(for spot: Spot, then take: @escaping ([String]) -> Void)
    func showSubmenu(beside row: CGRect, of menu: CGRect)
    func hideSubmenu()
}

extension AppWindows {
    public func hang(_ entry: SpotsModel.Entry) {
        float(entry, followsDrag: false)
    }

    public func focusWindow(_ id: String) {}

    public func showSettings() {}

    public func hideSettings() {}

    public func openStore(file: URL) {}

    public func alert(_ ask: AccessAlert) {}

    public func toast(_ note: ToastNote, of spot: String) {}
}
