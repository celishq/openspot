import OpenspotCore
import SwiftUI

struct SpotNumberView: View {
    let part: SpotPart
    var look: NumberLook = .stat
    let font: Font
    let leastScale: CGFloat
    var alignment: HorizontalAlignment = .leading
    var inset: CGFloat = 0

    var body: some View {
        switch look {
        case .ring: SpotNumberRing(part: part, inset: inset)
        case .bar: SpotNumberBar(part: part, leastScale: leastScale).padding(.horizontal, inset)
        case .list: SpotNumberList(part: part).padding(.horizontal, inset)
        case .series: SpotNumberSeries(part: part, leastScale: leastScale).padding(inset)
        case .stat: SpotNumberStat(part: part, font: font, leastScale: leastScale, alignment: alignment).padding(.horizontal, inset)
        }
    }
}
