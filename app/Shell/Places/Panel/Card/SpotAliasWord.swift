import OpenspotCore
import SwiftUI

struct SpotAliasWord: View {
    let model: SpotsModel
    let entry: String
    let isInSearch: Bool

    var body: some View {
        if isInSearch || !model.isPanelFixed, let word = model.searchPane.aliasWords[entry] {
            Text(word)
                .font(SpotType.detail)
                .modifier(SpotSecondaryText())
                .lineLimit(1)
                .fixedSize()
                .accessibilityLabel("Alias \(word)")
        }
    }
}
