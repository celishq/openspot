import OpenspotCore
import SwiftUI

extension PartColor {
    @MainActor var colour: SpotColor {
        switch self {
        case .accent: SpotTheme.accent
        case .good: SpotTheme.good
        case .warn: SpotTheme.warn
        case .bad: SpotTheme.bad
        case .hex(let value): SpotColor(system: Color(rgb: value))
        }
    }
}

extension Color {
    init(rgb: UInt32) {
        self.init(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }
}
