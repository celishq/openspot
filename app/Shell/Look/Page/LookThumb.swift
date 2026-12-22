import OpenspotCore
import SwiftUI

struct LookThumb: View {
    let look: ListedTheme
    let isDark: Bool
    var showsPick = true

    var body: some View {
        let colours = isDark ? look.colours.dark : look.colours.light
        let corner = CGFloat(look.layout.radius.card) * SpotTokens.pageLookThumbScale
        GeometryReader { space in
            let side = space.size.width
            let inset = side * SpotTokens.pageLookThumbInset
            let gap = side * SpotTokens.pageLookThumbGap
            let line = side * SpotTokens.pageLookThumbLine
            VStack(spacing: gap) {
                SpotRoundShape(radius: corner)
                    .fill(colours.glassTint.color)
                    .frame(height: side * SpotTokens.pageLookThumbField)
                    .overlay(alignment: .leading) {
                        Capsule().fill(colours.ink.color.opacity(SpotTheme.settingsStepFill)).frame(width: side * SpotTokens.pageLookThumbSearch, height: line).padding(.leading, gap)
                    }
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(0..<2, id: \.self) { column in
                            card(colours, corner: corner, side: side, line: line, gap: gap, isPicked: showsPick && row == 0 && column == 0)
                        }
                    }
                }
            }
            .padding(inset)
            .frame(width: side, height: side)
            .background(LinearGradient(colors: [colours.background.color, colours.background.color.mix(with: colours.ink.color, by: SpotTheme.settingsLookThumbShade)], startPoint: .top, endPoint: .bottom))
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(SpotRoundShape(radius: SpotTokens.pageLookThumbCorner))
    }

    private func card(_ colours: Theme.Appearance, corner: CGFloat, side: CGFloat, line: CGFloat, gap: CGFloat, isPicked: Bool) -> some View {
        let shape = SpotRoundShape(radius: corner)
        return shape
            .fill(colours.glassTint.color)
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: line) {
                    Circle().fill(colours.accent.color).frame(width: line * SpotTokens.pageLookThumbDot, height: line * SpotTokens.pageLookThumbDot)
                    Capsule().fill(colours.ink.color).frame(width: side * SpotTokens.pageLookThumbWords, height: line)
                }
                .padding(gap)
            }
            .overlay { if isPicked { shape.strokeBorder(colours.accent.color, lineWidth: line / 2) } }
    }
}
