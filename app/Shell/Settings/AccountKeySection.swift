import OpenspotCore
import SwiftUI

struct AccountKeySection: View {
    let npub: String
    let copy: () -> Void
    let replace: () -> Void
    @State private var isShown = false

    var body: some View {
        Section(isExpanded: $isShown) {
            HStack {
                VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
                    Text("Public key")
                    Text(npub)
                        .font(SpotType.settingsLine.monospaced())
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: SpotTokens.settingsValueGap)
                Button("Copy", action: copy)
            }
            HStack {
                VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
                    Text("Replace key")
                    Text("When your key may have leaked. Your handle and spots stay yours.")
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: SpotTokens.settingsValueGap)
                Button("Replace Key…", action: replace)
            }
        } header: {
            Text("Key")
                .font(SpotType.settingsGroup)
                .foregroundStyle(.primary)
        }
    }
}
