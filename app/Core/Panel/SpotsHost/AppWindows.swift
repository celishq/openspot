import Foundation

@MainActor
public protocol AppWindows: AnyObject {
    func float(_ entry: SpotsModel.Entry, followsDrag: Bool)
    func hang(_ entry: SpotsModel.Entry)
    func land(_ id: String)
    func openStore(file: URL)
    func alert(_ ask: AccessGrant)
    func showAppTile(for access: MacAccess)
    func hideAppTile()
    func toast(_ note: ToastNote, of spot: String)
    func chooseFiles(for spot: Spot, then take: @escaping ([String]) -> Void)
    func showSubmenu(beside row: CGRect, of menu: ActionMenuFrame, in home: MenuHome)
    func hideSubmenu()
}

extension AppWindows {
    public func hang(_ entry: SpotsModel.Entry) {
        float(entry, followsDrag: false)
    }

    public func openStore(file: URL) {}

    public func alert(_ ask: AccessGrant) {}

    public func showAppTile(for access: MacAccess) {}

    public func hideAppTile() {}

    public func toast(_ note: ToastNote, of spot: String) {}
}
