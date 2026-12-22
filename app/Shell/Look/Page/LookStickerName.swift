import OpenspotCore
import SwiftUI

struct LookStickerName: View {
    let name: String
    @Binding var isNaming: Bool
    let rename: (String) -> Void
    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        if isNaming {
            TextField("Name", text: $draft)
                .labelsHidden()
                .textFieldStyle(.plain)
                .font(SpotType.pageLine)
                .padding(SpotTokens.pageLookWords)
                .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.skinsFrameCorner))
                .padding(-SpotTokens.pageLookWords)
                .focused($isFocused)
                .onAppear {
                    draft = name
                    isFocused = true
                }
                .onSubmit(keep)
                .onExitCommand { isNaming = false }
                .onChange(of: isFocused) { _, isIn in if !isIn { keep() } }
        } else {
            Text(name)
                .font(SpotType.pageLine)
                .lineLimit(1)
                .contentShape(Rectangle())
                .onTapGesture { isNaming = true }
                .help("Click to rename")
        }
    }

    private func keep() {
        guard isNaming else { return }
        isNaming = false
        if draft != name { rename(draft) }
    }
}
