import OpenspotCore
import SwiftUI

struct SpotWorkMark: View {
    var side = SpotTokens.glyph
    @Environment(\.spotIsOnSolid) private var isOnSolid
    @Environment(\.colorScheme) private var scheme

    private var isLarge: Bool {
        side >= SpotTokens.glyph
    }

    var body: some View {
        ProgressView()
            .progressViewStyle(.circular)
            .controlSize(isLarge ? .regular : .small)
            .environment(\.colorScheme, isOnSolid ? (scheme == .dark ? .light : .dark) : scheme)
            .frame(width: side, height: side)
            .accessibilityElement()
            .accessibilityLabel("Running")
    }
}
