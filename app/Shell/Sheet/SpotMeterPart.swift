import OpenspotCore
import SwiftUI

struct SpotMeterPart {
    let from: Double
    let to: Double
    let colour: Color

    @MainActor static func parts(of reading: NumberReading?, colour: SpotColor) -> [SpotMeterPart] {
        guard reading?.fill != nil else { return [] }
        return (reading?.parts ?? []).map { part in
            SpotMeterPart(from: part.from, to: part.to, colour: (part.color?.colour ?? colour).opacity(part.strength).color)
        }
    }
}
