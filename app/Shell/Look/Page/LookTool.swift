import OpenspotCore
import SwiftUI

struct LookTool: View {
    let title: String
    let detail: String
    let symbol: String
    var isWorking = false
    let action: () -> Void
    @State private var isOver = false
    private let shape = SpotRoundShape(radius: SpotTokens.lookToolCorner)

    var body: some View {
        Button(action: action) {
            HStack(spacing: SpotTokens.pageRowGap) {
                ZStack {
                    SpotRoundShape(radius: SpotTokens.lookToolIconCorner)
                        .fill(Color.accentColor.opacity(SpotTheme.settingsToolIconFill))
                    if isWorking {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: symbol)
                            .foregroundStyle(Color.accentColor)
                    }
                }
                .frame(width: SpotTokens.lookToolIcon, height: SpotTokens.lookToolIcon)
                VStack(alignment: .leading, spacing: SpotTokens.pageHeroLine) {
                    Text(title)
                        .font(SpotType.pageLine)
                        .fontWeight(.medium)
                    Text(detail)
                        .font(SpotType.pageLine)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(SpotTokens.lookToolPadding)
            .background(isOver ? Color.primary.opacity(SpotTheme.settingsChosenFill) : SpotTheme.settingsToolCard, in: shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), lineWidth: SpotTokens.pageRim))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { if isOver != $0 { isOver = $0 } }
        .disabled(isWorking)
    }
}
