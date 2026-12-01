import SwiftUI

struct StoreReadmeText: View {
    let shown: Text

    init(_ text: AttributedString) {
        var styled = text
        for (intent, range) in text.runs[AttributeScopes.FoundationAttributes.InlinePresentationIntentAttribute.self] where intent?.contains(.code) == true {
            styled[range].font = SpotType.readmeCode
        }
        for (link, range) in text.runs[AttributeScopes.FoundationAttributes.LinkAttribute.self] where link != nil {
            styled[range].foregroundColor = SpotTheme.accent.color
        }
        for (intent, range) in text.runs[AttributeScopes.FoundationAttributes.PresentationIntentAttribute.self] {
            guard let kind = intent?.components.first?.kind else {
                styled[range].font = SpotType.readmeGap
                continue
            }
            guard case .header(let level) = kind else { continue }
            styled[range].font = SpotType.readmeHeading(level)
        }
        let space = Text(verbatim: "\u{2009}")
        shown = styled.runs[AttributeScopes.FoundationAttributes.InlinePresentationIntentAttribute.self].reduce(Text(verbatim: "")) { shown, part in
            let piece = Text(AttributedString(styled[part.1]))
            guard part.0?.contains(.code) == true else { return Text("\(shown)\(piece)") }
            return Text("\(shown)\(space)\(piece.customAttribute(StoreCodeFill.Code()))\(space)")
        }
    }

    var body: some View {
        shown.textRenderer(StoreCodeFill(fill: SpotTheme.ink.opacity(SpotTheme.track).color))
    }
}
