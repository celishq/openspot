import OpenspotCore
import SwiftUI

struct SpotRing: View {
    let parts: [SpotMeterPart]
    let line: CGFloat
    var track: Color = SpotTheme.ink.opacity(SpotTheme.track).color

    init(fill: Double, line: CGFloat, colour: Color = SpotTheme.ink.color, track: Color = SpotTheme.ink.opacity(SpotTheme.track).color) {
        self.init(parts: [SpotMeterPart(from: 0, to: fill, colour: colour)], line: line, track: track)
    }

    init(parts: [SpotMeterPart], line: CGFloat, track: Color = SpotTheme.ink.opacity(SpotTheme.track).color) {
        self.parts = parts
        self.line = line
        self.track = track
    }

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: line)
            ForEach(parts.indices, id: \.self) { index in
                let part = parts[index]
                Circle()
                    .trim(from: part.from, to: parts.count > 1 ? Swift.max(part.from, part.to - SpotTokens.ringPartGap) : part.to)
                    .rotation(.degrees(-90))
                    .stroke(part.colour, style: StrokeStyle(lineWidth: line, lineCap: parts.count > 1 ? .butt : .round))
            }
        }
        .padding(line / 2)
    }
}
