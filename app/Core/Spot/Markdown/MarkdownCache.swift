import Synchronization

final class MarkdownCache: Sendable {
    static let shared = MarkdownCache()
    static let limit = 8

    private let kept = Mutex<[String: [MarkdownBlock]]>([:])

    func blocks(typed markdown: String) -> [MarkdownBlock] {
        if let kept = kept.withLock({ $0[markdown] }) { return kept }
        let blocks = MarkdownBlock.blocks(typed: markdown)
        kept.withLock { kept in
            if kept.count >= Self.limit { kept.removeAll() }
            kept[markdown] = blocks
        }
        return blocks
    }

    func readAhead(_ blocks: [TextBlock]) {
        for block in blocks.flatMap(\.children) { _ = self.blocks(of: block) }
    }

    func blocks(of block: TextBlock) -> [MarkdownBlock]? {
        guard BlockKind.text.holds(block), block.value(BlockKind.variantKey) == BlockKind.markdown else { return nil }
        return blocks(typed: block.value("value") ?? "")
    }
}
