import OpenspotCore
import SwiftUI

struct SpotCornerMark: View {
    enum Label {
        case symbol(String)
        case word(String)
    }

    let label: Label
    let size: SpotSize
    var isLeading = false

    var body: some View {
        let inset = SurfaceEdge(card: size).rim - SpotTokens.cornerMark / 2
        let cap = SpotRoundShape(radius: SpotTokens.cornerMarkRadius)
        face
            .foregroundStyle(SpotTheme.ink)
            .frame(minWidth: SpotTokens.cornerMark, minHeight: SpotTokens.cornerMark, maxHeight: SpotTokens.cornerMark)
            .background(SpotTheme.cornerFill, in: cap)
            .overlay(cap.strokeBorder(SpotTheme.ink.opacity(SpotTheme.track)))
            .offset(x: isLeading ? inset : -inset, y: inset)
    }

    @ViewBuilder
    private var face: some View {
        switch label {
        case .symbol(let symbol):
            Image(systemName: symbol).font(SpotType.cornerFault)
        case .word(let word):
            Text(word).font(SpotType.cornerWord).lineLimit(1).fixedSize().padding(.horizontal, SpotTokens.cornerWordPadding)
        }
    }
}
