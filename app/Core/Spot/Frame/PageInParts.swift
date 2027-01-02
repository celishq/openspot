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
        let shown = TextBlock.blocks(in: page)
        let known = Dictionary(shown.compactMap { block in id(of: block).map { ($0, block) } }) { first, _ in first }
        let (old, next) = (PageSections(shown), PageSections(blocks))
        let sections = next.all.flatMap { section in
            (section.contains(where: isLoading) ? old.named(section.first.flatMap(id)) : nil) ?? section.map { offering($0, as: id(of: $0).flatMap { known[$0] }) }
        }
        let base = next.all.isEmpty ? shown : old.replaced(by: sections)
        let rest = next.others.filter { !RootKey.starts($0) && !isLoading($0) }.map { block in
            id(of: block).map { known[$0] != nil } == true ? block.dropping([offered], children: []) : block
        }
        let text = base.map(\.text).joined(separator: "\n")
        return rest.isEmpty ? text : FrameStream(rest.map(\.text).joined(separator: "\n"), after: text).text
    }

    private static func offering(_ block: TextBlock, as before: TextBlock?) -> TextBlock {
        guard let before else { return block }
        let fields = block.fields.filter { $0.key != offered } + before.fields.filter { $0.key == offered }
        return TextBlock(fields: fields, firstLine: block.firstLine)
    }

    private static func isLoading(_ block: TextBlock) -> Bool {
        block.flag(BlockKind.loadingKey) == true
    }

    private static func id(of block: TextBlock) -> String? {
        block.fields.first?.value
    }
}
