import AppKit
import SwiftUI

/// The strokes through done words, one for each line of the text, drawn from the first to the last. A field can't strike
/// its words, and a text breaks its lines at other words than a field does.
struct Strike: Shape {
    let text: String
    /// A font never changes, so each thread may read it.
    nonisolated(unsafe) let font: NSFont

    func path(in area: CGRect) -> Path {
        let lines = widths(in: area.width), pitch = area.height / CGFloat(max(lines.count, 1))
        let height = font.ascender - font.descender + font.leading
        let middle = (pitch - height) / 2 + font.ascender - font.xHeight / 2
        return Path { path in
            for (index, width) in lines.enumerated() {
                let y = area.minY + pitch * CGFloat(index) + middle
                path.move(to: CGPoint(x: area.minX, y: y))
                path.addLine(to: CGPoint(x: area.minX + width, y: y))
            }
        }
    }

    /// The width of the words on each line, broken as a field breaks them.
    private func widths(in width: CGFloat) -> [CGFloat] {
        let storage = NSTextStorage(string: text, attributes: [.font: font]), layout = NSLayoutManager()
        let box = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        box.lineFragmentPadding = 0
        layout.addTextContainer(box)
        storage.addLayoutManager(layout)
        var widths: [CGFloat] = []
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: box)) { _, _, _, glyphs, _ in
            let line = (text as NSString).substring(with: layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil))
            let words = line.replacing(#/\s+$/#, with: "")
            widths.append(min((words as NSString).size(withAttributes: [.font: font]).width, width))
        }
        return widths
    }
}
