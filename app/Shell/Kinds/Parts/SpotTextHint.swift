import OpenspotCore
import SwiftUI

struct SpotTextHint: View {
    let words: String?

    var body: some View {
        if let words {
            Text(words)
                .foregroundStyle(SpotTheme.ink.opacity(SpotTheme.secondary))
                .allowsHitTesting(false)
        }
    }
}
