enum SheetFoot {
    private static let id = "openspot.foot"
    private static let classes = "gap-inner card:hidden"
    private static let bottom = "bottom"

    static func blocks(of blocks: [TextBlock]) -> [TextBlock] {
        let buttons = blocks.filter(holds)
        guard !buttons.isEmpty else { return [] }
        return [TextBlock(BlockKind.box.word, id, [(ViewNode.classKey, classes)])] + buttons.map(placed)
    }

    private static func holds(_ block: TextBlock) -> Bool {
        BlockKind.button.holds(block) && block.value("scope") == CommandAction.Scope.spot.rawValue && block.value(BlockKind.pinKey) == bottom
    }

    private static func placed(_ button: TextBlock) -> TextBlock {
        button.dropping(["scope"], children: []).replacing(ViewNode.parentKey, with: id)
    }
}
