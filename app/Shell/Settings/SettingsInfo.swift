import OpenspotCore
import SwiftUI

struct SettingsInfo: View {
    let text: String
    @State private var isShown = false

    var body: some View {
        Button { isShown.toggle() } label: {
            Image(systemName: "info.circle")
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .help(text)
        .accessibilityLabel(text)
        .popover(isPresented: $isShown, arrowEdge: .bottom) {
            Text(text)
                .font(SpotType.pageLine)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: SpotTokens.pageInfoWidth, alignment: .leading)
                .padding(SpotTokens.pageInfoPadding)
        }
    }
}
