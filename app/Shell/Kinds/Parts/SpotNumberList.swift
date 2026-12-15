import OpenspotCore
import SwiftUI

struct SpotNumberList: View {
    let part: SpotPart
    @Environment(\.spotIsOnSolid) private var isOnSolid

    var body: some View {
        let pieces = part.number?.parts ?? []
        let marks = SpotMeterPart.parts(of: part.number, colour: part.tint(onSolid: isOnSolid))
        return VStack(alignment: .leading, spacing: SpotType.lineGap) {
            ForEach(pieces.indices, id: \.self) { index in
                HStack(spacing: SpotTokens.colorBarGap) {
                    Capsule()
                        .fill(marks.indices.contains(index) ? marks[index].colour : part.tint(onSolid: isOnSolid).color)
                        .frame(width: SpotTokens.colorBarWidth)
                    Text(pieces[index].title ?? "")
                        .foregroundStyle(SpotTheme.ink(onSolid: isOnSolid))
                        .lineLimit(1)
                    Spacer(minLength: SpotTokens.placeGap)
                    Text(pieces[index].text)
                        .monospacedDigit()
                        .modifier(SpotSecondaryText())
                        .lineLimit(1)
                        .fixedSize()
                }
                .font(SpotType.detail)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
