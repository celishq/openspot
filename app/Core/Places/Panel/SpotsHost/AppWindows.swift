import Foundation

@MainActor
public protocol AppWindows: AnyObject {
    func float(_ entry: SpotsModel.Entry, as kind: FloatKind, followsDrag: Bool)
    func raise(_ id: String) -> Bool
    var floatRoom: CGSize { get }
    func land(_ id: String)
    func showDesktop(_ cards: [DesktopCard])
    var wallpapers: [Wallpaper] { get }
    func show(_ wallpapers: [Wallpaper]) -> Bool
    func openStore(file: URL)
    func alert(_ ask: AccessGrant)
    func showAccessDrag(into access: MacAccess?)
    func toast(_ note: ToastNote, of spot: String)
    func chooseFiles(for spot: Spot, then take: @escaping ([String]) -> Void)
    func chooseFiles(_ pick: FilePick, then take: @escaping ([String]) -> Void)
    func showSubmenu(beside row: CGRect, of menu: ActionMenuFrame, in home: MenuHome)
    func hideSubmenu()
    func openTimeline(spot: String?)
}

extension AppWindows {
    public func raise(_ id: String) -> Bool { false }

    public var floatRoom: CGSize { CGSize(width: SpotTokens.width(columns: 16), height: SpotTokens.sheetMaxHeight) }

    public func showDesktop(_ cards: [DesktopCard]) {}

    public var wallpapers: [Wallpaper] { [] }

    public func show(_ wallpapers: [Wallpaper]) -> Bool { true }

    public func openStore(file: URL) {}

    public func alert(_ ask: AccessGrant) {}

    public func showAccessDrag(into access: MacAccess?) {}

    public func toast(_ note: ToastNote, of spot: String) {}

    public func openTimeline(spot: String?) {}

    public func chooseFiles(_ pick: FilePick, then take: @escaping ([String]) -> Void) {}
}
