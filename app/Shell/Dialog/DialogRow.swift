import OpenspotCore
import SwiftUI

struct DialogRow<Mark: View, Words: View>: View {
    var alignment: VerticalAlignment = .top
    @ViewBuilder let mark: Mark
    @ViewBuilder let words: Words

    var body: some View {
        HStack(alignment: alignment, spacing: SpotTokens.dialogGap) {
            mark
                .frame(width: SpotTokens.dialogTile)
            words
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
