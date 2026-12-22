import OpenspotCore
import SwiftUI

struct LookSearchField: View {
    let prompt: String
    @Binding var text: String
    @FocusState private var isFocused: Bool

    var body: some View {
        let shape = Capsule()
        HStack(spacing: SpotTokens.pageLookWords) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $text, prompt: Text(prompt))
                .labelsHidden()
                .textFieldStyle(.plain)
                .focused($isFocused)
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.tertiary)
                    .help("Clear")
                    .accessibilityLabel("Clear")
            }
        }
        .font(SpotType.pageLead)
        .padding(.horizontal, SpotTokens.pageLookBlockInset)
        .frame(height: SpotTokens.pageLookRailItem + SpotTokens.pageLookWords)
        .background(Color.primary.opacity(SpotTheme.settingsQuieterFill), in: shape)
        .overlay { shape.strokeBorder(isFocused ? Color.accentColor : .clear, lineWidth: SpotTokens.pageLookRing) }
        .contentShape(shape)
        .onTapGesture { isFocused = true }
    }
}
