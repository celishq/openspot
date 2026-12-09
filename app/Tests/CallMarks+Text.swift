@testable import OpenspotCore

extension CallMarks {
    init(text: String) {
        self.init(blocks: TextBlock.blocks(in: text))
    }
}
