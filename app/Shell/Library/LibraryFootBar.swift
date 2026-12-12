import OpenspotCore
import SwiftUI

struct LibraryFootBar<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack {
            content
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .padding(SpotTokens.libraryMargin)
    }
}
