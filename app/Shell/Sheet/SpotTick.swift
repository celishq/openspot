import OpenspotCore
import SwiftUI

struct SpotTick<Words: View>: View {
    @Environment(\.spotIsOnSolid) private var isOnSolid
    let isOn: Bool
    let words: Words
    var ring: SpotColor?
    var isSmall = false
    let onPress: (Bool) -> Void

    var body: some View {
        HStack(spacing: SpotTokens.wordsGap) {
            Button { onPress(!isOn) } label: {
                mark
                    .foregroundStyle(colour.opacity(isOn ? SpotTheme.secondary : 1))
                    .frame(width: isSmall ? SpotTokens.cardTickWidth : SpotTokens.listIconSize)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(isOn ? "Open again" : "Done")
            words.opacity(isOn ? SpotTheme.secondary : 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var colour: SpotColor {
        ring ?? SpotTheme.ink(onSolid: isOnSolid)
    }

    @ViewBuilder
    private var mark: some View {
        if isSmall, !isOn {
            Circle()
                .strokeBorder(colour, lineWidth: SpotTokens.cardTickLine)
                .frame(width: SpotTokens.cardTickRing, height: SpotTokens.cardTickRing)
        } else {
            Image(systemName: isSmall ? "checkmark" : (isOn ? "checkmark.circle.fill" : "circle"))
                .font((isSmall ? SpotType.detail : SpotType.body).weight(isSmall ? .bold : .regular))
                .imageScale(isSmall ? .small : .large)
        }
    }
}
