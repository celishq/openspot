import Foundation

public struct ViewTree: Equatable, Sendable {
    public static let empty = ViewTree(blocks: [], root: nil, kinds: [])
    private static let footPrefix = "openspot.row-foot."
    private static let footClasses = "flex-row gap-inner card:hidden"

    public let style: Style
    public let isWritten: Bool
    public private(set) var children: [String] = []
    public private(set) var nodes: [String: ViewNode] = [:]
    public private(set) var faults: [String] = []
    public private(set) var places: Set<Style.Variant> = []
    private var drawnSizes: Set<SpotSize> = []
    public private(set) var listed: Set<String> = []
    public private(set) var holdsItems = false
    public private(set) var holdsScroll = false
    private(set) var order: [String] = []
    private var rows: [String: Row] = [:]
    private var colors: [String: PartColor] = [:]
    private var headings: [String: String] = [:]
    public private(set) var headingIDs: Set<String> = []
    public private(set) var stack: CardStack?
    private(set) var filledRows: Set<String> = []
    private var rowButtons: [String: [String]] = [:]

    var holdsRowButtons: Bool {
        !rowButtons.isEmpty
    }

    var rowButtonIDs: [String] {
        let buttons = Set(rowButtons.values.joined())
        return order.filter(buttons.contains)
    }

    func foot(of row: String?) -> [String] {
        guard let row, rowButtons[row] != nil else { return [] }
        return [Self.footPrefix + row]
    }

    private struct Row: Equatable, Sendable {
        let parent: String?
        let style: StyleCache.Kept
    }

    public func node(_ id: String) -> ViewNode? {
        nodes[id]
    }

    public func color(of id: String) -> PartColor? {
        colors[id]
    }

    public func draws(on size: SpotSize) -> Bool {
        drawnSizes.contains(size)
    }

    func drawsView(on size: SpotSize) -> Bool {
        shown(in: Style.Variant.card(size)).contains { nodes[$0]?.source != nil }
    }

    public var answerSize: SpotSize? {
        [SpotSize.large, .strip].first { size in Style.Variant(size: size).map(places.contains) == true }
    }

    func group(of id: String) -> String? {
        guard let box = (nodes[id]?.parent ?? rows[id]?.parent).flatMap({ nodes[$0] }), box.kind == .box, listed.contains(box.id) else { return nil }
        return headings[box.id]
    }

    public func partIDs(shownIn places: [Set<Style.Variant>], adding foot: [String] = []) -> [String] {
        let shown = Set(places.flatMap { shown(in: $0, adding: foot) })
        return order.filter { id in
            guard shown.contains(id), let node = nodes[id], node.part != nil else { return false }
            return node.kind == .choice || isWritten && !listed.contains(id)
        }
    }

    mutating func set(_ value: String, of id: String) {
        nodes[id]?.part?.set(value)
    }

    func confirm(of id: String) -> String? {
        nodes[id]?.block.value("confirm")
    }

    mutating func lead(_ id: String, with icon: Icon) {
        guard nodes[id]?.part?.icon == nil else { return }
        nodes[id]?.part?.icon = icon
    }

    func changedParts(from other: ViewTree) -> [String]? {
        var same = other
        for (id, node) in nodes { same.nodes[id]?.part = node.part }
        guard same == self else { return nil }
        let changed = order.filter { nodes[$0]?.part != other.nodes[$0]?.part }
        return changed.isEmpty ? nil : changed
    }

    public var drawsOnBar: Bool {
        places.contains(.menubar)
    }

    public func children(of node: ViewNode, page: Int) -> [String] {
        guard let stack, stack.id == node.id else { return node.children }
        return stack.pages.isEmpty ? [] : [stack.pages[min(max(page, 0), stack.pages.count - 1)]]
    }

    public func shown(in active: Set<Style.Variant>, page: Int? = nil, adding foot: [String] = []) -> [String] {
        guard style.resolved(for: active).isHidden != true else { return [] }
        var shown: [String] = []
        var next = Array((children + foot).reversed())
        while let id = next.popLast() {
            if let row = rows[id], row.style.style.resolved(for: active).isHidden != true { shown.append(id) }
            guard let node = nodes[id], node.style.resolved(for: active).isHidden != true else { continue }
            shown.append(id)
            next += (page.map { children(of: node, page: $0) } ?? node.children).reversed()
        }
        return shown
    }

    public func words(in place: Style.Variant, page: Int) -> [String] {
        shown(in: [place], page: page).compactMap { id in
            guard let node = nodes[id], node.kind == .text || node.kind == .item, node.style.named.contains(place) else { return nil }
            return node.title ?? node.value
        }
    }

    static func id(of block: TextBlock, in kinds: [BlockKind]) -> String? {
        guard block.fields.first?.key != BlockKind.button.word || block.value("scope") == nil, !Frame.isSearch(block) else { return nil }
        return patchID(of: block, in: kinds)
    }

    static func patchID(of block: TextBlock, in kinds: [BlockKind]) -> String? {
        guard let first = block.fields.first, !first.value.isEmpty, first.key != BlockKind.option.word,
              FrameRoot.isKind(first.key, in: kinds) else { return nil }
        return first.value
    }

    func unwritten(showing blocks: [TextBlock], root: TextBlock, kinds: [BlockKind], presses: Bool) -> ViewTree {
        var shown = ViewTree(blocks: blocks, root: root, kinds: kinds, isWritten: presses)
        shown.faults = faults
        return shown
    }

    init(blocks: [TextBlock], root: TextBlock?, kinds: [BlockKind], styles: StyleCache = .shared, isWritten written: Bool? = nil) {
        let rootClasses = root?.value(ViewNode.classKey)
        style = rootClasses.map(styles.style(of:)) ?? Style()
        faults += style.unknown.map { "the root has an unknown class: \($0)" }
        var found: [String: TextBlock] = [:]
        for block in blocks {
            guard let id = Self.id(of: block, in: kinds), found[id] == nil else { continue }
            found[id] = block
            order.append(id)
        }
        let named = order.filter { id in found[id]?.value(ViewNode.parentKey).map { $0 != id && found[$0] != nil } ?? false }
        let holders = Set(found.values.compactMap { $0.value(ViewNode.parentKey) })
        isWritten = written ?? (rootClasses != nil || order.contains { id in found[id].map { BlockKind.items.holds($0) && ($0.value(ViewNode.classKey) != nil || holders.contains(id)) } == true })
        if written == nil, !isWritten {
            faults += order.filter { found[$0].map { $0.fields.first?.key == BlockKind.box.word && !BlockKind.items.holds($0) } == true || named.contains($0) }.map { "the part \($0) needs a layout, so give the root a class" }
        }
        var parents: [String: String] = [:]
        for id in order {
            guard let parent = found[id]?.value(ViewNode.parentKey) else { continue }
            if found[parent] != nil {
                parents[id] = parent
            } else if isWritten {
                faults.append("the part \(id) names the parent \(parent), which no part has")
            }
        }
        for id in order {
            var seen: Set<String> = []
            var next = parents[id]
            while let at = next, seen.insert(at).inserted {
                if at == id {
                    parents[id] = nil
                    faults.append("the part \(id) sits inside itself")
                    break
                }
                next = parents[at]
            }
        }
        var held: [String: [String]] = [:]
        for id in order {
            if let parent = parents[id] { held[parent, default: []].append(id) } else { children.append(id) }
        }
        let isList = { (id: String?) in id.flatMap { found[$0] }.map(BlockKind.items.holds) == true }
        for (list, ids) in held where isList(list) {
            for (heading, box) in zip(ids, ids.dropFirst()) {
                guard let text = found[heading], text.fields.first?.key == BlockKind.text.word, let group = found[box], BlockKind.box.holds(group),
                      !BlockKind.items.holds(group), let words = text.value("value") else { continue }
                headings[box] = words
                headingIDs.insert(heading)
            }
        }
        for (id, block) in found where headings[id] == nil && isList(parents[id]) && BlockKind.box.holds(block) { headings[id] = block.value("title") }
        let isBox = { (id: String?) in id.flatMap { found[$0] }.map(BlockKind.box.holds) == true }
        let kindOf = { (block: TextBlock) in BlockKind.of(block, in: kinds) ?? BlockKind.holder(of: block) }
        let styleOf = { (block: TextBlock) in block.value(ViewNode.classKey).map(styles.style(of:)) ?? Style() }
        var footed: [String: String] = [:]
        for id in order {
            guard let block = found[id], kindOf(block) == .button, let row = parents[id], let item = found[row], kindOf(item) == .item,
                  isList(parents[row]) || isBox(parents[row]) && isList(parents[row].flatMap { parents[$0] }) else { continue }
            let probe = ViewNode(id: id, kind: .button, parent: row, block: block, style: styleOf(block), classes: block.value(ViewNode.classKey), styles: styles, children: held[id] ?? [], partKind: BlockKind.of(block, in: kinds))
            guard probe.isFilled(in: [.sheet]) else { continue }
            footed[id] = Self.footPrefix + row
            rowButtons[row, default: []].append(id)
        }
        var rowIDs: [(id: String, block: TextBlock, style: Style, classes: String?, partKind: BlockKind?)] = []
        for id in order {
            guard let block = found[id] else { continue }
            let partKind = BlockKind.of(block, in: kinds)
            guard let kind = partKind ?? BlockKind.holder(of: block) else { continue }
            let classes = block.value(ViewNode.classKey)
            let style = classes.map(styles.style(of:)) ?? Style()
            faults += style.unknown.map { "the part \(id) has an unknown class: \($0)" }
            places.formUnion(style.named)
            let parent = parents[id]
            let isListed = isList(parent) || isBox(parent) && isList(parent.flatMap { parents[$0] })
            if kind == .item, held[id] == nil, isListed || written == nil && !isWritten && parent == nil {
                rowIDs.append((id, block, style, classes, partKind))
                continue
            }
            nodes[id] = ViewNode(id: id, kind: kind, parent: footed[id] ?? parent, block: block, style: style, classes: classes, styles: styles, children: (held[id] ?? []).filter { footed[$0] == nil }, partKind: partKind)
        }
        let drawsRows = !isWritten && !places.union(style.named).isEmpty
        var rowsListed: Set<String> = []
        for row in rowIDs {
            if drawsRows {
                nodes[row.id] = ViewNode(id: row.id, kind: .item, parent: parents[row.id], block: row.block, style: row.style, classes: row.classes, styles: styles, children: [], partKind: row.partKind)
            } else {
                rows[row.id] = Row(parent: parents[row.id], style: styles.kept(row.style, classes: row.classes, grows: row.style.grows))
                if parents[row.id] != nil { rowsListed.insert(row.id) }
            }
        }
        let owned = nodes.compactMapValues { $0.kind == .choice ? nil : $0.block.value("color").flatMap(PartColor.init(text:)) }
        for id in order where nodes[id] != nil {
            var seen: Set<String> = []
            var next: String? = id
            while let at = next, seen.insert(at).inserted, owned[at] == nil { next = parents[at] }
            if let colour = next.flatMap({ owned[$0] }) { colors[id] = colour }
        }
        holdsItems = nodes.values.contains { $0.kind == .items }
        holdsScroll = nodes.values.contains { $0.style.scrolls }
        let tree = nodes
        let holder = { (id: String?) in id.flatMap { tree[$0] } }
        listed = Set(nodes.values.filter { node in
            guard let parent = holder(node.parent) else { return false }
            return parent.kind == .items || parent.kind == .box && holder(parent.parent)?.kind == .items
        }.map(\.id)).union(rowsListed)
        for (row, buttons) in rowButtons {
            let id = Self.footPrefix + row
            let foot = TextBlock(fields: [.init(key: BlockKind.box.word, value: id), .init(key: ViewNode.classKey, value: Self.footClasses)])
            nodes[id] = ViewNode(id: id, kind: .box, parent: nil, block: foot, style: styles.style(of: Self.footClasses), classes: Self.footClasses, styles: styles, children: buttons, partKind: nil)
        }
        let listedRows = isWritten ? listed : written == nil ? Set(nodes.keys).union(rowIDs.map(\.id)) : []
        faults += order.filter { !listedRows.contains($0) && nodes[$0]?.kind == .item }.map(BlockKind.placedItemFault(of:))
        for (id, node) in nodes where node.part?.isPressable == true && (!isWritten || listed.contains(id)) {
            nodes[id]?.part = nil
        }
        for id in order {
            guard let node = nodes[id], let parent = node.parent, nodes[parent] != nil || rows[parent] != nil else { continue }
            let container = nodes[parent]
            if node.kind == .box, container?.kind == .box, listed.contains(id) {
                faults.append("the box \(id) sits inside the group \(parent), so it and the blocks inside it do not show. A group is one level deep")
            } else if listed.contains(parent), container?.kind != .box {
                faults.append("the block \(id) sits inside the item \(parent), so it does not show. An item is one block")
            }
        }
        places.formUnion(self.style.named)
        stack = CardStack(order: order, nodes: nodes)
        filledRows = Self.filledRows(in: nodes)
        drawnSizes = Set(SpotSize.cards.filter { size in
            !places.isDisjoint(with: Style.Variant.card(size)) && shown(in: Style.Variant.card(size)).contains { id in
                guard let node = nodes[id] else { return false }
                return node.kind != .box && node.kind != .items && !listed.contains(id)
            }
        })
    }
}
