import SwiftUI

/// The paper of a sticker, in the order of its keys, ⌘1 to ⌘5. Each has an ink of its own hue, and confetti from across
/// the wheel.
enum StickerColor: String, CaseIterable, Codable {
    case yellow, blue, green, pink, purple

    var name: String { rawValue.capitalized }

    var ink: Color {
        switch self {
        case .yellow: Color(red: 0.23, green: 0.18, blue: 0.06)
        case .blue: Color(red: 0.07, green: 0.17, blue: 0.28)
        case .green: Color(red: 0.11, green: 0.21, blue: 0.08)
        case .pink: Color(red: 0.3, green: 0.08, blue: 0.15)
        case .purple: Color(red: 0.18, green: 0.11, blue: 0.31)
        }
    }

    /// The paper from its glued top, through its face, to its lit and bent foot.
    var paper: Gradient {
        let (top, face, foot) = switch self {
        case .yellow: (Color(red: 0.95, green: 0.82, blue: 0.36), Color(red: 1, green: 0.9, blue: 0.49), Color(red: 1, green: 0.94, blue: 0.63))
        case .blue: (Color(red: 0.56, green: 0.77, blue: 0.92), Color(red: 0.67, green: 0.86, blue: 0.98), Color(red: 0.78, green: 0.92, blue: 1))
        case .green: (Color(red: 0.64, green: 0.82, blue: 0.5), Color(red: 0.75, green: 0.91, blue: 0.62), Color(red: 0.84, green: 0.96, blue: 0.74))
        case .pink: (Color(red: 0.95, green: 0.62, blue: 0.71), Color(red: 1, green: 0.73, blue: 0.81), Color(red: 1, green: 0.83, blue: 0.88))
        case .purple: (Color(red: 0.71, green: 0.64, blue: 0.9), Color(red: 0.82, green: 0.76, blue: 0.97), Color(red: 0.9, green: 0.86, blue: 1))
        }
        return Gradient(stops: [
            .init(color: top, location: 0), .init(color: face, location: 0.13), .init(color: face, location: 0.7),
            .init(color: foot, location: 0.94), .init(color: top, location: 1.03)
        ])
    }

    var confetti: Scraps {
        let colors = switch self {
        case .yellow: [0x4A7FE0, 0x7C62D6, 0xFF7A66, 0x35B3A4, 0xFFFDF6]
        case .blue: [0xFF9A4D, 0xFF6F61, 0xF5C542, 0x3A4FA0, 0xFFFDF6]
        case .green: [0xD9488F, 0x8A5BD1, 0xFF8A5C, 0x2F6FB5, 0xFFFDF6]
        case .pink: [0x1FA39A, 0x3E6FC4, 0x7DBB5C, 0xF2B632, 0xFFFDF6]
        case .purple: [0xF2C230, 0x8CC152, 0xFF7F5E, 0x1F9E9A, 0xFFFDF6]
        }
        return Scraps(colors: colors, finish: .paper)
    }
}
