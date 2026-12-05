import OpenspotCore
import SwiftUI

struct PhraseField: View {
    @Binding var phrase: String

    var body: some View {
        TextEditor(text: $phrase)
            .font(.body.monospaced())
            .frame(height: SpotTokens.settingsPhraseHeight)
            .scrollContentBackground(.hidden)
            .padding(SpotTokens.settingsPhrasePadding)
            .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.settingsPhraseCorner))
    }
}
