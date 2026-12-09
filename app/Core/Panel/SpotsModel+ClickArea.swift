import Foundation

extension SpotsModel {
    public var clickArea: CGRect? {
        guard arranging != .library else { return nil }
        let area = backdrop.insetBy(dx: SpotTokens.halo, dy: SpotTokens.halo)
        return peekPane.rect.map(area.union) ?? area
    }

    public var handleArea: CGRect? {
        isShown && !isArranging && openSheetID == nil ? SpotTokens.fieldHandleRect : nil
    }
}
