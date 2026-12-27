import OpenspotCore
import SwiftUI

struct HubFootBar<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        SpotGlassGroup {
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
