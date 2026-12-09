import Foundation

extension SpotsModel {
    public var clickArea: CGRect? {
        guard arranging != .library else { return libraryClickArea }
        let area = backdrop.insetBy(dx: SpotTokens.halo, dy: SpotTokens.halo)
        return peekPane.rect.map(area.union) ?? area
    }

    private var libraryClickArea: CGRect? {
        guard libraryDock == .docked else { return nil }
        let menu = menuFrame?.rect
        guard library.isPaneShown else { return menu ?? .zero }
        let reach = SpotTokens.halo - SpotTokens.cornerMark
        let cards = backdrop.insetBy(dx: reach, dy: reach)
        return menu.map(cards.union) ?? cards
    }

    public var handleArea: CGRect? {
        isShown && !isArranging && openSheetID == nil ? SpotTokens.fieldHandleRect : nil
    }
}
