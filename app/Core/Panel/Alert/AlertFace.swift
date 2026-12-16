import Foundation

public struct AlertFace: Equatable, Sendable {
    static let rows = 2
    private static let rowLimit = 4

    public let tree: ViewTree
    public let isOwn: Bool
    private let hasFoot: Bool

    init(words sender: String?, title: String, detail: String?, hasButtons: Bool) {
        let sender = sender.map { TextBlock("text", PanelAlert.ownPrefix + "sender", [("class", "font-detail text-secondary truncate"), ("value", $0)]) }
        let words = [sender].compactMap { $0 } + Self.words(title: title, detail: detail, clamped: true)
        tree = ViewTree(blocks: words, root: RootKey.block([.init(key: "class", value: "gap-1")]), kinds: BlockKind.all)
        isOwn = false
        hasFoot = hasButtons
    }

    init(own blocks: [TextBlock]) throws {
        tree = ViewTree(blocks: blocks, root: RootKey.block([.init(key: "class", value: "gap-inner")]), kinds: BlockKind.all)
        if let fault = tree.faults.first { throw SpotError.fault("In `--view`, \(fault).") }
        isOwn = true
        hasFoot = false
    }

    public var inset: CGSize {
        isOwn ? CGSize(width: SpotTokens.padding, height: SpotTokens.padding) : CGSize(width: SpotTokens.alertInset, height: SpotTokens.alertGap)
    }

    static func size(columns: Int) -> SpotSize {
        SpotSize(columns: columns, rows: rows)
    }

    func height(columns: Int) -> CGFloat {
        let width = SpotTokens.width(columns: columns) - 2 * inset.width
        guard let content = tree.height(in: width, variants: Style.Variant.card(Self.size(columns: columns))) else { return SpotTokens.height(rows: Self.rowLimit) }
        let foot = hasFoot ? SpotTokens.alertGap + SpotTokens.alertButton + SpotTokens.padding : inset.height
        return min(max(inset.height + content + foot, SpotTokens.cell), SpotTokens.height(rows: Self.rowLimit))
    }

    static func words(title: String, detail: String?, clamped: Bool = false, in box: String? = nil) -> [TextBlock] {
        let parent = box.map { [(ViewNode.parentKey, $0)] } ?? []
        let own = PanelAlert.ownPrefix
        return [
            TextBlock("text", own + "title", parent + [("class", "font-title" + (clamped ? " truncate" : "")), ("value", title)]),
            detail.map { TextBlock("text", own + "detail", parent + [("class", "font-detail text-secondary" + (clamped ? " line-clamp-4" : "")), ("value", $0)]) }
        ].compactMap { $0 }
    }
}
