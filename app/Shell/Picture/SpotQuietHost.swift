import AppKit
import OpenspotCore

@MainActor
final class SpotQuietHost: SpotsHost {
    static let shared = SpotQuietHost()

    nonisolated deinit {}

    func dismiss(returnsFocus: Bool) {}
    func show() {}
    func present() {}
    func takeFocus() {}
    func open(_ url: URL) {}
    func applyConfig(_ config: Config) {}
    func paint(_ colours: Theme.Colours, corners: Theme.Radius) { SpotLoadedTheme.shared.paint(colours, corners: corners) }
    func layOut(_ layout: Theme.Layout) { SpotLoadedTheme.shared.lay(layout) }
    func widen() { SpotLoadedTheme.shared.widen() }
    func setEntryKey(on isOn: Bool) {}
    func hold(_ keys: [GlobalKey]) {}
    func chooseFiles(for spot: Spot, then take: @escaping ([String]) -> Void) {}
    func showSubmenu(beside row: CGRect, of menu: ActionMenuFrame, in home: MenuHome) {}
    func hideSubmenu() {}
    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool { true }
    func reach(_ rect: CGRect?) {}
    func float(_ entry: SpotsModel.Entry, as kind: FloatKind, followsDrag: Bool) {}
    func land(_ id: String) {}
    var isPointerOverDrop: Bool { false }
    var draggedPaths: [String] { [] }
    var isMouseDown: Bool { false }
    func mediaType(of path: String) -> String { "" }
    var pastedPaths: [String] { [] }
    func copy(_ file: URL) {}
    func prepare(_ items: [SpotItem], glyphs: [String]) async {}
    func prepareCards(glyphs: [String]) {}

    func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void) {
        body()
        completion()
    }

    func length(of motion: PanelMotion) -> TimeInterval {
        0
    }
}
