import OpenspotCore
import SwiftUI

struct MarkFill: TextRenderer {
    struct Mark: TextAttribute {}

    struct Link: TextAttribute {
        let url: URL
    }

    enum Shape {
        case capsule, rounded
    }

    let fill: Color
    var shape = Shape.capsule
    var link: Color?
    var hover: CGPoint?

    static func text(_ message: String) -> Text {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let parsed = (try? AttributedString(markdown: message, options: options)) ?? AttributedString(message)
        return parsed.runs.reduce(Text(verbatim: "")) { text, run in
            let words = String(parsed[run.range].characters)
            guard run.inlinePresentationIntent?.contains(.code) == true else { return Text("\(text)\(Text(verbatim: words))") }
            let key = Text(verbatim: "\u{2009}\(words)\u{2009}").customAttribute(Mark())
            return Text("\(text)\(Text(verbatim: "\u{2009}"))\(key)\(Text(verbatim: "\u{2009}"))")
        }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let hovered = hover.flatMap { point in
            layout.flatMap { $0 }.first { $0[Link.self] != nil && $0.typographicBounds.rect.contains(point) }?[Link.self]
        }
        for line in layout {
            var marked: CGRect?
            for run in line {
                if run[Mark.self] != nil {
                    marked = marked.map { $0.union(run.typographicBounds.rect) } ?? run.typographicBounds.rect
                } else if let rect = marked {
                    draw(rect, in: &context)
                    marked = nil
                }
            }
            if let marked { draw(marked, in: &context) }
            for run in line {
                context.draw(run)
                if let link, let hovered, run[Link.self] == hovered {
                    let bounds = run.typographicBounds
                    let under = CGRect(x: bounds.rect.minX, y: bounds.origin.y + SpotTokens.markdownLinkDrop, width: bounds.width, height: SpotTokens.markdownLinkLine)
                    context.fill(Path(under), with: .color(link))
                }
            }
        }
    }

    private func draw(_ rect: CGRect, in context: inout GraphicsContext) {
        let padded = rect.insetBy(dx: SpotTokens.toastKeySpace - SpotTokens.hintKeyPadding, dy: 0)
        let path = shape == .capsule ? Capsule().path(in: padded) : SpotRoundShape(radius: SpotTokens.markdownCodeRadius).path(in: padded)
        context.fill(path, with: .color(fill))
    }
}
