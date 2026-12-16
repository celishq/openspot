import OpenspotCore
import SwiftUI

struct HubFootBar<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GlassEffectContainer(spacing: 0) {
            HStack {
                content
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .padding(SpotTokens.hubMargin)
    }
}
