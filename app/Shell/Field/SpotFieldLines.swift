import AppKit

@MainActor
enum SpotFieldLines {
    private struct Key: Equatable {
        let parts: [String]
        let width: CGFloat
        let font: NSFont
    }

    private static var last: (key: Key, parts: [String])?

    static func broken(_ parts: [String], width: CGFloat, font: NSFont) -> [String] {
        let key = Key(parts: parts, width: width, font: font)
        if let last, last.key == key { return last.parts }
        let breaks = starts(of: parts.joined(), width: width, font: font)
        var offset = 0
        let result = parts.map { part in
            let units = Array(part.utf16)
            var out: [UInt16] = []
            for (index, unit) in units.enumerated() {
                if breaks.contains(offset + index) { out.append(contentsOf: "\n".utf16) }
                out.append(unit)
            }
            offset += units.count
            return String(decoding: out, as: UTF16.self)
        }
        last = (key, result)
        return result
    }

    private static func starts(of text: String, width: CGFloat, font: NSFont) -> Set<Int> {
        let content = NSTextContentStorage()
        let layout = NSTextLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layout.textContainer = container
        content.addTextLayoutManager(layout)
        let style = NSMutableParagraphStyle()
        style.lineBreakStrategy = []
        content.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: [.font: font, .paragraphStyle: style]))
        var starts: Set<Int> = []
        layout.enumerateTextLayoutFragments(from: layout.documentRange.location, options: [.ensuresLayout]) { fragment in
            let base = content.offset(from: content.documentRange.location, to: fragment.rangeInElement.location)
            for line in fragment.textLineFragments where line.characterRange.location > 0 {
                starts.insert(base + line.characterRange.location)
            }
            return true
        }
        return starts
    }
}
