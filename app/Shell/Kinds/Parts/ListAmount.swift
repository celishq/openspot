import OpenspotCore
import SwiftUI

struct ListAmount: View {
    let text: String

    var body: some View {
        Text(text)
            .font(SpotType.body.weight(.semibold).monospacedDigit())
            .foregroundStyle(SpotTheme.ink)
            .lineLimit(1)
            .fixedSize()
    }
}
