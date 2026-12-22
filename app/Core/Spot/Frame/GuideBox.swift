import Foundation

struct GuideBox {
    private static let frameClasses = "gap-inner"
    private static let pageClasses = "gap-0"
    private static let headClasses = "gap-1.5 px-1.5 pt-2"
    private static let rowsClasses = "gap-3 px-1.5 pt-4"
    private static let detailedRowsClasses = "gap-4 px-1.5 pt-4"
    private static let rowClasses = "flex-row items-center gap-3"
    private static let iconClasses = "size-4 shrink-0 text-accent"
    private static let buttonsClasses = "gap-inner pt-4"

    private let block: TextBlock
    private let id: String
    private let rows: [TextBlock]
    private let buttons: [TextBlock]

    private init?(_ block: TextBlock, among blocks: [TextBlock]) {
        guard BlockKind.guide.holds(block), let id = block.value(BlockKind.guide.word) else { return nil }
        let parts = blocks.filter { $0.value(ViewNode.parentKey) == id }
        self.block = block
        self.id = id
        rows = parts.filter(Self.isRow)
        buttons = parts.filter(Self.isButton)
    }

    private static func isRow(_ block: TextBlock) -> Bool {
        BlockKind.item.holds(block)
    }

    private static func isButton(_ block: TextBlock) -> Bool {
        BlockKind.button.holds(block) && block.value("scope") == nil
    }

    static func laidOut(_ blocks: [TextBlock]) -> [TextBlock] {
        let guides = blocks.compactMap { GuideBox($0, among: blocks) }
        guard !guides.isEmpty else { return blocks }
        let byID = Dictionary(guides.map { ($0.id, $0) }) { first, _ in first }
        let rest = blocks.flatMap { block in
            if BlockKind.guide.holds(block), let guide = block.value(BlockKind.guide.word).flatMap({ byID[$0] }) { return guide.top }
            if isRow(block) || isButton(block), block.value(ViewNode.parentKey).flatMap({ byID[$0] }) != nil { return [] }
            guard RootKey.starts(block), block.value(ViewNode.classKey) == nil else { return [block] }
            return [block.replacing(ViewNode.classKey, with: frameClasses)]
        }
        return rest + guides.flatMap(\.foot)
    }

    private var top: [TextBlock] {
        [Self.box(id, in: block.value(ViewNode.parentKey), Self.classes(Self.pageClasses, of: block))] + head + body
    }

    private var head: [TextBlock] {
        let headID = "\(id).head"
        let words = [("title", "font-heading"), ("detail", "font-subheading text-secondary")].compactMap { key, classes in
            block.value(key).map { TextBlock("text", "\(id).\(key)", [("parent", headID), ("class", classes), ("value", $0)]) }
        }
        return words.isEmpty ? [] : [Self.box(headID, in: id, Self.headClasses)] + words
    }

    private var body: [TextBlock] {
        guard !rows.isEmpty else { return [] }
        let rowsID = "\(id).rows"
        let isDetailed = rows.contains { $0.value("detail") != nil }
        return [Self.box(rowsID, in: id, isDetailed ? Self.detailedRowsClasses : Self.rowsClasses)] + rows.flatMap { Self.row($0, in: rowsID) }
    }

    private var foot: [TextBlock] {
        guard !buttons.isEmpty else { return [] }
        let footID = "\(id).buttons"
        return [Self.box(footID, in: id, Self.buttonsClasses)] + buttons.map { $0.replacing(ViewNode.parentKey, with: footID) }
    }

    private static func row(_ item: TextBlock, in rowsID: String) -> [TextBlock] {
        guard let id = item.value(BlockKind.item.word) else { return [] }
        let title = item.value("title") ?? id
        let icon = item.value("icon").map { [TextBlock("picture", "\(id).icon", [("parent", id), ("class", iconClasses), ("value", $0)])] } ?? []
        let words = item.value("detail").map {
            [
                box("\(id).words", in: id, "grow"),
                TextBlock("text", "\(id).title", [("parent", "\(id).words"), ("value", title)]),
                TextBlock("text", "\(id).detail", [("parent", "\(id).words"), ("class", "font-detail text-secondary"), ("value", $0)])
            ]
        } ?? [TextBlock("text", "\(id).title", [("parent", id), ("class", "grow"), ("value", title)])]
        return [box(id, in: rowsID, classes(rowClasses, of: item))] + icon + words
    }

    private static func classes(_ own: String, of block: TextBlock) -> String {
        [own, block.value(ViewNode.classKey)].compactMap(\.self).joined(separator: " ")
    }

    private static func box(_ id: String, in parent: String?, _ classes: String) -> TextBlock {
        TextBlock("box", id, (parent.map { [("parent", $0)] } ?? []) + [("class", classes)])
    }
}
