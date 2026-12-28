import CoreGraphics

extension MarkdownBlock {
    private static let codeLetterShare: CGFloat = 0.62

    static func height(of blocks: [MarkdownBlock], in room: CGFloat?, width: @escaping (Substring) -> CGFloat) -> CGFloat {
        blocks.map { $0.height(in: room, width: width) }.reduce(0, +) + CGFloat(max(blocks.count - 1, 0)) * SpotTokens.markdownBlockGap
    }

    private static var face: CGFloat {
        CGFloat(SpotTokens.layout.type.body)
    }

    private func height(in room: CGFloat?, width: @escaping (Substring) -> CGFloat) -> CGFloat {
        let line = Self.face + SpotTokens.textLeading
        let words = { (text: String, less: CGFloat) in
            CGFloat(ViewTree.lines(of: text, width: width, room: room.map { $0 - less }, limit: nil)) * line
        }
        switch self {
        case .text(let paragraphs):
            return paragraphs.enumerated().map { index, paragraph in
                let scale = (Self.face + SpotTokens.markdownHeadingRise(paragraph.level)) / Self.face
                let lines = ViewTree.lines(of: String(paragraph.text.characters), width: { width($0) * scale }, room: room, limit: nil)
                let gaps = index == 0 ? 0 : paragraph.level == nil ? 1 : 2
                return CGFloat(lines) * (Self.face * scale + SpotTokens.textLeading + (paragraph.level == nil ? 0 : SpotTokens.textLineGap)) + CGFloat(gaps) * SpotTokens.markdownParagraphGap
            }.reduce(0, +)
        case .list(let items):
            let rows = items.map { words(String($0.text.characters), CGFloat($0.depth + 1) * SpotTokens.markdownMarkerWidth) }
            return rows.reduce(0, +) + CGFloat(max(items.count - 1, 0)) * SpotTokens.markdownLineGap
        case .quote(let text):
            return words(String(text.characters), SpotTokens.markdownCodePadding)
        case .code(let text):
            let lines = ViewTree.lines(of: text, width: { CGFloat($0.count) * Self.face * Self.codeLetterShare }, room: room.map { $0 - 2 * SpotTokens.markdownCodePadding }, limit: nil)
            return CGFloat(lines) * line + 2 * SpotTokens.markdownCodePadding
        case .table(let rows):
            return CGFloat(rows.count) * (line + SpotTokens.markdownLineGap) + SpotTokens.markdownLinkLine
        case .media:
            return SpotTokens.markdownMediaHeight
        case .rule:
            return SpotTokens.markdownLinkLine
        }
    }
}
