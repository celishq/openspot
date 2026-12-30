import CoreGraphics

public struct StillSheet: Equatable, Sendable {
    public let panel: SheetParts
    public let list: ItemList

    public init(output: Frame, variants: Set<Style.Variant> = [.sheet, .dark]) {
        var list = ItemList(items: output.items)
        list.take(perLine: output.columns)
        list.take(columns: output.listColumns)
        list.take(prompt: output.searchPrompt)
        var panel = SheetParts(output: output, variants: variants, row: list.selectedItem?.run)
        panel.fit(list)
        self.panel = panel
        self.list = list
    }

    public var size: CGSize {
        SpotTokens.sheetRect(list.lines, parts: panel, top: panel.holdsParts ? panel.top : .bare).size
    }
}
