import OpenspotCore
import SwiftUI

struct HubSectionHead: View {
    let model: SpotsModel
    let group: HubGroup
    let isFirst: Bool
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: SpotTokens.hubRowPadding) {
            HubSectionTitle(group: group, model: model)
            Button { model.fold(group.id) } label: {
                Image(systemName: group.isFolded ? "chevron.right" : "chevron.down")
                    .foregroundStyle(.tertiary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .spotShown(isHovered)
            .help(group.isFolded ? "Show \(group.title)" : "Hide \(group.title)")
            .accessibilityLabel(group.isFolded ? "Show \(group.title)" : "Hide \(group.title)")
        }
        .padding(.top, isFirst ? 0 : SpotTokens.hubHeadTop)
        .onHover { isHovered = $0 }
    }
}
