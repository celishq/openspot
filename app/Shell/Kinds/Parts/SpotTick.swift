import OpenspotCore
import SwiftUI

struct SpotTick<Words: View>: View {
    enum Size {
        case row, card
    }

    @Environment(\.spotIsOnSolid) private var isOnSolid
    @Environment(\.colorScheme) private var scheme
    let isOn: Bool
    let words: Words
    var colour: SpotColor?
    var size = Size.row
    let onPress: (Bool) -> Void

    var body: some View {
        HStack(spacing: SpotTokens.wordsGap) {
            Button { onPress(!isOn) } label: {
                mark
                    .foregroundStyle(ink.opacity(isOn ? SpotTheme.secondary : 1))
                    .frame(width: size == .card ? SpotTokens.cardTickWidth : SpotTokens.listIconSize)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(isOn ? "Open again" : "Done")
            words.opacity(isOn ? SpotTheme.secondary.amount(isDark: scheme == .dark) : 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var ink: SpotColor {
        colour ?? SpotTheme.ink(onSolid: isOnSolid)
    }

    @ViewBuilder
    private var mark: some View {
        switch (size, isOn) {
        case (.card, false):
            Circle()
                .strokeBorder(ink, lineWidth: SpotTokens.cardTickLine)
                .frame(width: SpotTokens.cardTickRing, height: SpotTokens.cardTickRing)
        case (.card, true):
            Image(systemName: "checkmark")
                .font(SpotType.detail.weight(.bold))
                .imageScale(.small)
        case (.row, _):
            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                .font(SpotType.body.weight(.regular))
                .imageScale(.large)
        }
    }
}
