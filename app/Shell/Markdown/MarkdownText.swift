import OpenspotCore
import SwiftUI

struct MarkdownText: View {
    let shown: Text
    let hasLinks: Bool
    @State private var hover: CGPoint?

    init(_ paragraphs: [MarkdownBlock.Paragraph]) {
        var joined = AttributedString()
        for (index, paragraph) in paragraphs.enumerated() {
            if index > 0 {
                var gap = AttributedString(paragraph.level == nil ? "\n\n" : "\n\n\n")
                gap.font = SpotType.markdownGap
                joined += gap
            }
            var text = paragraph.text
            if let level = paragraph.level { text.font = SpotType.markdownHeading(level) }
            joined += text
        }
        self.init(joined)
    }

    init(_ text: AttributedString) {
        var styled = text
        for (intent, range) in text.runs[AttributeScopes.FoundationAttributes.InlinePresentationIntentAttribute.self] where intent?.contains(.code) == true {
            styled[range].font = SpotType.markdownCode
        }
        for (link, range) in text.runs[AttributeScopes.FoundationAttributes.LinkAttribute.self] where link != nil {
            styled[range].foregroundColor = SpotTheme.accent.color
        }
        let space = Text(verbatim: "\u{2009}")
        hasLinks = styled.runs.contains { $0.link != nil }
        shown = styled.runs[AttributeScopes.FoundationAttributes.InlinePresentationIntentAttribute.self, AttributeScopes.FoundationAttributes.LinkAttribute.self].reduce(Text(verbatim: "")) { shown, part in
            var piece = Text(AttributedString(styled[part.2]))
            if let link = part.1 { piece = piece.customAttribute(MarkFill.Link(url: link)) }
            guard part.0?.contains(.code) == true else { return Text("\(shown)\(piece)") }
            return Text("\(shown)\(space)\(piece.customAttribute(MarkFill.Mark()))\(space)")
        }
    }

    var body: some View {
        let marked = shown.textRenderer(MarkFill(fill: SpotTheme.ink.opacity(SpotTheme.track).color, shape: .rounded, link: SpotTheme.accent.color, hover: hover))
        if hasLinks {
            marked.onContinuousHover { phase in
                switch phase {
                case .active(let point): hover = point
                case .ended: hover = nil
                }
            }
        } else {
            marked
        }
    }
}
