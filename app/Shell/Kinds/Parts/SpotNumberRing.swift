import OpenspotCore
import SwiftUI

struct SpotNumberRing: View {
    let part: SpotPart
    let inset: CGFloat
    @Environment(\.spotIsOnSolid) private var isOnSolid

    var body: some View {
        GeometryReader { room in
            let width = room.size.width - 2 * inset
            let height = room.size.height - 2 * inset
            let isBig = min(width, height) > SpotTokens.wordsRingSide
            let column = min(width, height - SpotType.smallLine - SpotType.lineGap)
            Group {
                if isBig {
                    VStack(alignment: .leading, spacing: SpotType.lineGap) {
                        SpotNumberTitle(part: part)
                        ringFace(isBig: true)
                    }
                    .padding(.horizontal, inset)
                } else if column >= SpotTokens.lineRingSide {
                    VStack(spacing: SpotType.lineGap) {
                        ringFace(isBig: false).padding(.horizontal, inset)
                        SpotNumberTitle(part: part)
                            .minimumScaleFactor(SpotType.leastWordsScale)
                            .frame(height: SpotType.smallLine)
                    }
                } else {
                    ringFace(isBig: false).padding(.horizontal, inset)
                }
            }
            .padding(.vertical, inset)
            .frame(width: room.size.width, height: room.size.height)
        }
    }

    private func ringFace(isBig: Bool) -> some View {
        GeometryReader { room in
            let side = min(room.size.width, room.size.height)
            let line = isBig ? SpotTokens.metricBigRingLine : side >= SpotTokens.glyph ? SpotTokens.metricRingLine : SpotTokens.lineRingLine
            ZStack {
                SpotRing(parts: SpotMeterPart.parts(of: part.number, colour: part.tint(onSolid: isOnSolid)), line: line, track: SpotTheme.ink(onSolid: isOnSolid).opacity(SpotTheme.track).color)
                VStack(spacing: 0) {
                    SpotNumberText(part: part)
                        .font(isBig ? SpotType.ringValue : SpotType.controlValue)
                        .minimumScaleFactor(SpotType.leastValueScale)
                    if isBig, let detail = part.detail {
                        Text(detail)
                            .font(SpotType.small)
                            .modifier(SpotSecondaryText())
                            .lineLimit(1)
                            .minimumScaleFactor(SpotType.leastWordsScale)
                    }
                }
                .padding(line / 2 + line + SpotTokens.ringInsideGap)
            }
            .frame(width: side, height: side)
            .frame(width: room.size.width, height: room.size.height)
        }
    }
}
