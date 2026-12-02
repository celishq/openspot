import OpenspotCore
import SwiftUI

struct SpotMeterPart {
    let from: Double
    let to: Double
    let colour: Color

    @MainActor static func parts(of reading: NumberReading?, colors: [String], colour: Color) -> [SpotMeterPart] {
        guard let reading else { return [] }
        let isSplit = reading.shares.count > 1
        var start = 0.0
        return reading.shares.enumerated().map { index, share in
            defer { start += share }
            let named = colors.indices.contains(index) ? SpotColorBar.color(colors[index]) : nil
            let shade = SpotTheme.accent.opacity(SpotTokens.partShades[Swift.min(index, SpotTokens.partShades.count - 1)]).color
            return SpotMeterPart(from: start, to: start + share, colour: named ?? (isSplit ? shade : colour))
        }
    }
}
