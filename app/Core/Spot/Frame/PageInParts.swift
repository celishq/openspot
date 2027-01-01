import Foundation

struct PageInParts: Sendable {
    static let end = Data("\n\(SheetFrames.mark)\n".utf8)
    private static let offered = "hides"

    let text: String
    let isWhole: Bool

    @concurrent static func reading(_ text: String, over shown: String?) async -> PageInParts {
        PageInParts(text, over: shown)
    }

    init(_ text: String, over shown: String?) {
        let blocks = TextBlock.blocks(in: text)
        isWhole = !blocks.contains(where: Self.isLoading)
        self.text = isWhole ? text : shown.map { Self.laid(blocks, over: $0) } ?? text
    }

    static func ends(_ body: Data, _ chunk: [UInt8]) -> Bool {
        chunk.last == end.last && (body.suffix(end.count) + chunk.suffix(end.count)).suffix(end.count) == end
    }

    private static func laid(_ blocks: [TextBlock], over page: String) -> String {
        let known = Set(TextBlock.blocks(in: page).compactMap(Self.id))
        let come = blocks.filter { !RootKey.starts($0) && !isLoading($0) }.map { block in
            id(of: block).map(known.contains) == true ? block.dropping([offered], children: []) : block
        }
        return come.isEmpty ? page : FrameStream(come.map(\.text).joined(separator: "\n"), after: page).text
    }

    private static func isLoading(_ block: TextBlock) -> Bool {
        block.flag(BlockKind.loadingKey) == true
    }

    private static func id(of block: TextBlock) -> String? {
        block.fields.first?.value
    }
}
