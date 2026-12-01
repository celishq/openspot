import SwiftUI

struct StoreReadmeText: View {
    let shown: AttributedString

    init(_ text: AttributedString) {
        var shown = text
        for (intent, range) in text.runs[AttributeScopes.FoundationAttributes.PresentationIntentAttribute.self] {
            guard let kind = intent?.components.first?.kind else {
                shown[range].font = SpotType.readmeGap
                continue
            }
            guard case .header(let level) = kind else { continue }
            shown[range].font = SpotType.readmeHeading(level)
            if level > 2 { shown[range].foregroundColor = .secondary }
        }
        self.shown = shown
    }

    var body: some View {
        Text(shown)
    }
}
