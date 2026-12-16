import OpenspotCore
import SwiftUI

struct SpotHint: View {
    let words: HintWords
    var activeKey: String?
    var isWorking = false
    var onPress: (String) -> Void = { _ in }
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        HStack(spacing: SpotTokens.hintGroupGap) {
            if isWorking {
                Image(systemName: "progress.indicator")
                    .symbolEffect(.variableColor.iterative, isActive: isShown)
            }
            ForEach(Array(words.groups.enumerated()), id: \.offset) { _, group in
                if let key = group.key {
                    Button { onPress(key) } label: { words(of: group).contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                } else {
                    words(of: group)
                }
            }
            if let due = words.due, isShown {
                TimelineView(.periodic(from: due.addingTimeInterval(-PanelAlert.longest), by: 60)) { Text(HintWords.timeLeft(until: due, at: $0.date)).monospacedDigit() }
            }
        }
        .font(SpotType.detail)
        .foregroundStyle(SpotTheme.glassInk)
        .lineLimit(1)
        .padding(.leading, words.groups.first?.key == nil ? SpotTokens.hintEndPadding : SpotTokens.hintKeyInset)
        .padding(.trailing, SpotTokens.hintEndPadding)
        .frame(height: SpotTokens.hintPillHeight)
        .modifier(SpotGlass(shape: SpotRoundShape(radius: SpotTokens.hintHeight / 2 + SpotTokens.hintPillInset), isBare: words.groups.isEmpty))
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func words(of group: HintWords.Group) -> some View {
        HStack(spacing: SpotTokens.hintKeyGap) {
            if let key = group.key {
                Text(key)
                    .padding(.horizontal, SpotTokens.hintKeyPadding)
                    .frame(height: SpotTokens.hintKeyHeight)
                    .background(SpotTheme.highlight.opacity(SpotTheme.track), in: Capsule())
                    .modifier(SpotSelectionRing(isSelected: key == activeKey, shape: Capsule(), width: SpotTokens.thinRing))
            }
            if !group.words.isEmpty {
                Text(group.words)
            }
        }
    }
}
