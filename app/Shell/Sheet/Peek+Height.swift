import AppKit
import OpenspotCore

extension Peek {
    @MainActor
    var height: CGFloat? {
        guard case .text(let text) = look else { return nil }
        let words = NSAttributedString(string: text, attributes: [.font: SpotType.bodyMeasure])
        let body = words.boundingRect(with: CGSize(width: SpotTokens.peekTextWidth, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading]).height
        let caption = self.caption == nil ? 0 : SpotType.lineGap + Self.line(SpotType.detailMeasure)
        return (body + Self.line(SpotType.bodyMeasure) + caption + SpotTokens.peekTextFrame).rounded(.up)
    }

    @MainActor
    private static func line(_ font: NSFont) -> CGFloat {
        NSLayoutManager().defaultLineHeight(for: font)
    }
}
