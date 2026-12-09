import Foundation

public struct CallMarks: Equatable, Sendable {
    public private(set) var start: String?
    public private(set) var ends: [String] = []
    public private(set) var hasEnd = false

    init() {}

    init(text: String) {
        let blocks = TextBlock.blocks(in: text)
        self.init(blocks: blocks, root: blocks.firstIndex(where: RootKey.starts))
    }

    init(blocks: [TextBlock], root: Int?) {
        for (index, block) in blocks.enumerated() where index == root || RootKey.isMark(block) {
            if start == nil { start = block.value(RootKey.call) }
            if let end = block.value(RootKey.end) { ends.append(end) }
            if block.fields.contains(where: { $0.key == RootKey.end.rawValue }) { hasEnd = true }
        }
    }
}
