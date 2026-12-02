import OpenspotCore
import SwiftUI

struct SpotTick<Words: View>: View {
    @Environment(\.spotIsOnSolid) private var isOnSolid
    let isOn: Bool
    let words: Words
    var ring: SpotColor?
    var isDot = false
    let onPress: (Bool) -> Void

    var body: some View {
        HStack(spacing: SpotTokens.wordsGap) {
            Button { onPress(!isOn) } label: {
                Image(systemName: isDot ? (isOn ? "checkmark" : "circle.fill") : (isOn ? "checkmark.circle.fill" : "circle"))
                    .font((isDot ? SpotType.detail : SpotType.body).weight(isDot ? .bold : .regular))
                    .imageScale(isDot ? .small : .large)
                    .foregroundStyle((ring ?? SpotTheme.ink(onSolid: isOnSolid)).opacity(isOn ? SpotTheme.secondary : 1))
                    .frame(width: isDot ? SpotTokens.cardTickWidth : SpotTokens.listIconSize)
                    .frame(maxHeight: .infinity)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(isOn ? "Open again" : "Done")
            words.opacity(isOn ? SpotTheme.secondary : 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
