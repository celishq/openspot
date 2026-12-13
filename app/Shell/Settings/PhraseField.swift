import OpenspotCore
import SwiftUI

struct PhraseField: View {
    @Binding var phrase: String

    var body: some View {
        TextEditor(text: $phrase)
            .font(.body.monospaced())
            .frame(height: SpotTokens.pagePhraseHeight)
            .scrollContentBackground(.hidden)
            .padding(SpotTokens.pagePhrasePadding)
            .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.pagePhraseCorner))
    }
}
