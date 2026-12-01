import AppKit
import OpenspotCore

final class FrameGutter: NSRulerView {
    override init(scrollView: NSScrollView?, orientation: NSRulerView.Orientation) {
        super.init(scrollView: scrollView, orientation: orientation)
        ruleThickness = SpotTokens.playgroundGutterWidth
    }

    required init(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let view = clientView as? NSTextView, let layout = view.textLayoutManager else { return }
        let attributes: [NSAttributedString.Key: Any] = [.font: SpotType.codeNumber, .foregroundColor: NSColor.tertiaryLabelColor]
        var number = 0
        layout.enumerateTextLayoutFragments(from: layout.documentRange.location, options: [.ensuresLayout]) { fragment in
            number += 1
            let frame = fragment.layoutFragmentFrame
            let top = convert(NSPoint(x: 0, y: frame.minY + view.textContainerInset.height), from: view).y
            guard top < rect.maxY else { return false }
            let label = NSAttributedString(string: "\(number)", attributes: attributes)
            let size = label.size()
            let line = fragment.textLineFragments.first?.typographicBounds.height ?? size.height
            label.draw(at: NSPoint(x: ruleThickness - size.width - SpotTokens.playgroundGutterGap, y: top + (line - size.height) / 2))
            return true
        }
    }
}
