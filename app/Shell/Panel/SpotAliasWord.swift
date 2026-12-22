import OpenspotCore
import SwiftUI

struct SpotAliasWord: View {
    let model: SpotsModel
    let entry: String

    var body: some View {
        if !model.isPanelFixed, let word = model.aliasWords[entry] {
            Text(word)
                .font(SpotType.detail)
                .modifier(SpotSecondaryText())
                .lineLimit(1)
                .fixedSize()
                .accessibilityLabel("Alias \(word)")
        }
    }
}
