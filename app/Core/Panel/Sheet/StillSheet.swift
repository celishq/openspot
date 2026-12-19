import CoreGraphics

public struct StillSheet: Equatable, Sendable {
    public let panel: SheetParts
    public let list: ItemList

    public init(output: Frame, variants: Set<Style.Variant> = [.sheet, .dark]) {
        var list = ItemList(items: output.items)
        list.take(perLine: output.columns)
        var panel = SheetParts(output: output, variants: variants)
        panel.fit(list)
        self.panel = panel
        self.list = list
    }

    public var size: CGSize {
        panel.holdsParts ? SpotTokens.panelRect(panel).size : SpotTokens.floatSize(list.lines)
    }
}
