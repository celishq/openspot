import OpenspotCore
import SwiftUI

struct SpotNumberStat: View {
    let part: SpotPart
    let font: Font
    let leastScale: CGFloat
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: SpotType.lineGap) {
            SpotNumberText(part: part)
                .font(font)
                .minimumScaleFactor(leastScale)
            if let title = part.title {
                Text(title).font(SpotType.detail).modifier(SpotSecondaryText()).lineLimit(1)
            }
        }
        .modifier(SpotColorBar(color: part.color))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    }
}
