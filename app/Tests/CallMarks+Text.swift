@testable import OpenspotCore

extension CallMarks {
    init(text: String) {
        let blocks = TextBlock.blocks(in: text)
        self.init(blocks: blocks, root: blocks.firstIndex(where: RootKey.starts))
    }
}
