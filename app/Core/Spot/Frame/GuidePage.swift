import Foundation

struct GuidePage {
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
    private let isDetailed: Bool

    private init?(_ block: TextBlock, among blocks: [TextBlock]) {
        guard BlockKind.guide.holds(block), let id = block.value(BlockKind.guide.word) else { return nil }
        self.block = block
        self.id = id
        isDetailed = blocks.contains { BlockKind.item.holds($0) && $0.value(ViewNode.parentKey) == id && $0.value("detail") != nil }
    }

    static func laidOut(_ blocks: [TextBlock]) -> [TextBlock] {
        let guides = blocks.compactMap { GuidePage($0, among: blocks) }
        guard !guides.isEmpty else { return blocks }
        let byID = Dictionary(guides.map { ($0.id, $0) }) { first, _ in first }
        var laid: [TextBlock] = []
        var begun: Set<String> = []
        func begin(_ box: TextBlock) {
            guard begun.insert(box.firstLine).inserted else { return }
            laid.append(box)
        }
        for block in blocks {
            if BlockKind.guide.holds(block), let guide = block.value(BlockKind.guide.word).flatMap({ byID[$0] }) {
                laid += guide.page
            } else if let guide = block.value(ViewNode.parentKey).flatMap({ byID[$0] }), BlockKind.item.holds(block) {
                begin(guide.rows)
                laid += guide.row(block)
            } else if let guide = block.value(ViewNode.parentKey).flatMap({ byID[$0] }), BlockKind.button.holds(block), block.value("scope") == nil {
                begin(guide.buttons)
                laid.append(block.replacing(ViewNode.parentKey, with: guide.buttonsID))
            } else if RootKey.starts(block), block.value(ViewNode.classKey) == nil {
                laid.append(block.replacing(ViewNode.classKey, with: Self.frameClasses))
            } else {
                laid.append(block)
            }
        }
        return laid
    }

    private var rowsID: String {
        "\(id).rows"
    }

    private var buttonsID: String {
        "\(id).buttons"
    }

    private var page: [TextBlock] {
        let headID = "\(id).head"
        let words = [
            block.value("title").map { TextBlock("text", "\(id).title", [("parent", headID), ("class", "font-heading"), ("value", $0)]) },
            block.value("detail").map { TextBlock("text", "\(id).detail", [("parent", headID), ("class", "font-subheading text-secondary"), ("value", $0)]) }
        ].compactMap(\.self)
        let head = words.isEmpty ? [] : [Self.box(headID, in: id, Self.headClasses)] + words
        return [Self.box(id, in: block.value(ViewNode.parentKey), Self.classes(Self.pageClasses, of: block))] + head
    }

    private var rows: TextBlock {
        Self.box(rowsID, in: id, isDetailed ? Self.detailedRowsClasses : Self.rowsClasses)
    }

    private var buttons: TextBlock {
        Self.box(buttonsID, in: id, Self.buttonsClasses)
    }

    private func row(_ item: TextBlock) -> [TextBlock] {
        guard let id = item.value(BlockKind.item.word) else { return [] }
        let title = item.value("title") ?? id
        let icon = item.value("icon").map { [TextBlock("picture", "\(id).icon", [("parent", id), ("class", Self.iconClasses), ("value", $0)])] } ?? []
        let words = item.value("detail").map {
            [
                Self.box("\(id).words", in: id, "grow"),
                TextBlock("text", "\(id).title", [("parent", "\(id).words"), ("value", title)]),
                TextBlock("text", "\(id).detail", [("parent", "\(id).words"), ("class", "font-detail text-secondary"), ("value", $0)])
            ]
        } ?? [TextBlock("text", "\(id).title", [("parent", id), ("class", "grow"), ("value", title)])]
        return [Self.box(id, in: rowsID, Self.classes(Self.rowClasses, of: item))] + icon + words
    }

    private static func classes(_ own: String, of block: TextBlock) -> String {
        [own, block.value(ViewNode.classKey)].compactMap(\.self).joined(separator: " ")
    }

    private static func box(_ id: String, in parent: String?, _ classes: String) -> TextBlock {
        TextBlock("box", id, (parent.map { [("parent", $0)] } ?? []) + [("class", classes)])
    }
}
