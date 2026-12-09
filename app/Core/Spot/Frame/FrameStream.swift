import Foundation

struct FrameStream: Sendable {
    let text: String
    let drawn: String?
    let changed: [TextBlock]

    init(_ text: String, after drawn: String?, apart: Set<String> = []) {
        let lines = SpotLines(text)
        let blocks = lines.blocks
        guard lines.end.map(apart.contains) != true else {
            self.text = text
            self.drawn = drawn
            changed = []
            return
        }
        let drawing = blocks.filter(Self.draws)
        guard !drawing.isEmpty, let base = drawn, !blocks.contains(where: RootKey.starts) else {
            self.text = text
            self.drawn = drawing.isEmpty ? drawn : text
            changed = []
            return
        }
        let kept = Frame.grouping(SpotLines(base).blocks.filter { RootKey.starts($0) || Self.draws($0) })
        let grouped = Frame.grouping(drawing)
        let parts = Set(kept.filter(BlockKind.number.holds).flatMap { $0.children.compactMap { $0.fields.first?.value } })
        let isChild = { (block: TextBlock) in BlockKind.option.holds(block) || BlockKind.number.holds(block) && block.fields.first.map { parts.contains($0.value) } == true }
        var skipped: [TextBlock] = []
        var merged = TextBlock.patching(kept, with: grouped.filter { !isChild($0) }, skipped: &skipped) { block in
            RootKey.starts(block) ? nil : block.fields.first.flatMap { $0.value.isEmpty ? nil : $0.value }
        }
        for option in grouped where isChild(option) {
            let id = option.fields.first?.value
            if let index = merged.firstIndex(where: { $0.children.contains { $0.fields.first?.value == id } }) {
                merged[index] = merged[index].replacing(child: option)
            } else {
                merged.append(option)
            }
        }
        let whole = merged.map { ([$0] + $0.children).map(\.text).joined(separator: "\n") }.joined(separator: "\n")
        let marks = [RootKey.call.rawValue: lines.call, RootKey.end.rawValue: lines.end].compactMap { key, value in value.map { TextBlock.Field(key: key, value: $0) } }
        self.text = ([whole] + (marks.isEmpty ? [] : [TextBlock(fields: marks.sorted { $0.key < $1.key }).text])).joined(separator: "\n")
        self.drawn = whole
        changed = skipped
    }

    @concurrent static func next(_ text: String, after drawn: String?, apart: Set<String> = []) async -> FrameStream {
        FrameStream(text, after: drawn, apart: apart)
    }

    private static func draws(_ block: TextBlock) -> Bool {
        block.fields.first.map { $0.key != RootKey.frame.rawValue } ?? false
    }
}
