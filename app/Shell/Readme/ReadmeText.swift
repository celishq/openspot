import OpenspotCore
import SwiftUI

struct ReadmeText: View {
    let shown: Text

    init(_ paragraphs: [ReadmeBlock.Paragraph]) {
        var joined = AttributedString()
        for (index, paragraph) in paragraphs.enumerated() {
            if index > 0 {
                var gap = AttributedString(paragraph.level == nil ? "\n\n" : "\n\n\n")
                gap.font = SpotType.readmeGap
                joined += gap
            }
            var text = paragraph.text
            if let level = paragraph.level { text.font = SpotType.readmeHeading(level) }
            joined += text
        }
        self.init(joined)
    }

    init(_ text: AttributedString) {
        var styled = text
        for (intent, range) in text.runs[AttributeScopes.FoundationAttributes.InlinePresentationIntentAttribute.self] where intent?.contains(.code) == true {
            styled[range].font = SpotType.readmeCode
        }
        for (link, range) in text.runs[AttributeScopes.FoundationAttributes.LinkAttribute.self] where link != nil {
            styled[range].foregroundColor = SpotTheme.accent.color
        }
        let space = Text(verbatim: "\u{2009}")
        shown = styled.runs[AttributeScopes.FoundationAttributes.InlinePresentationIntentAttribute.self].reduce(Text(verbatim: "")) { shown, part in
            let piece = Text(AttributedString(styled[part.1]))
            guard part.0?.contains(.code) == true else { return Text("\(shown)\(piece)") }
            return Text("\(shown)\(space)\(piece.customAttribute(MarkFill.Mark()))\(space)")
        }
    }

    var body: some View {
        shown.textRenderer(MarkFill(fill: SpotTheme.ink.opacity(SpotTheme.track).color, shape: .rounded))
    }
}
