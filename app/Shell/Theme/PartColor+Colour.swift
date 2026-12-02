import OpenspotCore
import SwiftUI

extension PartColor {
    @MainActor var colour: SpotColor {
        switch self {
        case .accent: SpotTheme.accent
        case .good: SpotTheme.good
        case .warn: SpotTheme.warn
        case .bad: SpotTheme.bad
        case .hex(let value): SpotColor(system: Color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255))
        }
    }
}
