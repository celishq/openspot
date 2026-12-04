import Foundation

extension SpotsModel {
    public var clickArea: CGRect? {
        guard arranging != .full else { return nil }
        let area = backdrop.insetBy(dx: SpotTokens.halo, dy: SpotTokens.halo)
        return peekRect.map(area.union) ?? area
    }

    public var handleArea: CGRect? {
        isShown && !isArranging && openSheetID == nil ? SpotTokens.fieldHandleRect : nil
    }
}
