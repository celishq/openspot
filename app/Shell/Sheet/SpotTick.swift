import OpenspotCore
import SwiftUI

struct SpotTick<Words: View>: View {
    @Environment(\.spotIsOnSolid) private var isOnSolid
    let isOn: Bool
    let words: Words
    var ring: SpotColor?
    let onPress: (Bool) -> Void

    var body: some View {
        HStack(spacing: SpotTokens.wordsGap) {
            Button { onPress(!isOn) } label: {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(SpotType.body.weight(.regular))
                    .imageScale(.large)
                    .foregroundStyle((ring ?? SpotTheme.ink(onSolid: isOnSolid)).opacity(isOn ? SpotTheme.secondary : 1))
                    .frame(width: SpotTokens.listIconSize)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(isOn ? "Open again" : "Done")
            words.opacity(isOn ? SpotTheme.secondary : 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
