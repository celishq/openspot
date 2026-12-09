public struct FrameRoot: Equatable, Sendable {
    public let block: TextBlock?
    public let isPicture: Bool
    public let isMark: Bool
    public let end: String?
    public let call: String?
    public let help: String?
    let index: Int?

    public init(text: String) {
        let lines = SpotLines(text)
        self.init(blocks: lines.blocks, kinds: BlockKind.all, end: lines.end, call: lines.call)
    }

    init(blocks: [TextBlock], kinds: [BlockKind], end: String? = nil, call: String? = nil) {
        self.call = call
        isPicture = blocks.contains { block in block.fields.first.map { Self.isKind($0.key, in: kinds) } ?? false }
        index = blocks.firstIndex(where: RootKey.starts)
        block = index.map { blocks[$0] }
        isMark = !isPicture && blocks.isEmpty
        self.end = end
        help = blocks.lazy.filter { [RootKey.error.rawValue, RootKey.help.rawValue].contains($0.fields.first?.key) }.compactMap { $0.value(RootKey.help) }.first
    }

    static func isKind(_ word: String, in kinds: [BlockKind]) -> Bool {
        BlockKind.lists.contains { $0.word == word } || kinds.contains { $0.word == word } || word.contains(".") && !word.hasPrefix(".")
    }
}
