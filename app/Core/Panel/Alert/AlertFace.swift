import Foundation

public struct AlertFace: Equatable, Sendable {
    static let rowLimit = 4

    public let tree: ViewTree
    public let rows: Int

    init(sender: String?, title: String, detail: String?, blocks: [TextBlock], hasButtons: Bool) {
        let sender = sender.map { TextBlock("text", PanelAlert.ownPrefix + "sender", [("class", "font-detail text-secondary truncate"), ("value", $0)]) }
        let words = [sender].compactMap { $0 } + Self.words(title: title, detail: detail, clamped: true)
        tree = ViewTree(blocks: words + blocks, root: RootKey.block([.init(key: "class", value: "gap-1")]), kinds: BlockKind.all)
        let width = SpotTokens.width(columns: SpotTokens.columns) - 2 * SpotTokens.padding
        let buttons = hasButtons ? SpotTokens.alertButton + SpotTokens.placeGap : 0
        let height = (tree.height(in: width, variants: [.card]) ?? .infinity) + buttons + 2 * SpotTokens.padding
        rows = (1..<Self.rowLimit).first { SpotTokens.height(rows: $0) >= height } ?? Self.rowLimit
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
