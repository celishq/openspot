import SwiftUI

extension Style {
    /// A widget of macOS, as Reminders draws a list.
    @MainActor static func macos(dark: Bool, _ color: SheetColor) -> Style {
        let ink = Color.primary
        return Style(material: AnyView(WidgetPlate(dark: dark)), width: 288, minHeight: 200, insets: EdgeInsets(top: 20, leading: 20, bottom: 16, trailing: 20), titleFont: .system(size: 15, weight: .bold, design: .rounded), font: .systemFont(ofSize: 13), ink: ink, faint: .secondary, tick: color.accent, box: .ring, titleInk: color == .graphite ? ink : color.accent, gap: 6, row: 28, pad: 6, isRuled: true, toolInk: .secondary, confetti: color.confetti, tools: CGSize(width: 13, height: 16), toolRest: 0.7)
    }
}

private extension SheetColor {
    /// The accent color of macOS by this name.
    var accent: Color {
        switch self {
        case .blue: .blue
        case .green: .green
        case .pink: .pink
        case .purple: .purple
        case .graphite: .gray
        default: .orange
        }
    }

    /// Metals, but the ones close to the accent.
    var confetti: Scraps {
        let blue = 0x3C7BEA, cyan = 0x35B8D6, violet = 0x8C5BE8, pink = 0xE8579A, gold = 0xE2B24A, green = 0x4CB782, silver = 0xC9CED6
        let colors = switch self {
        case .blue: [violet, pink, gold, green, silver]
        case .green: [blue, violet, pink, gold, silver]
        case .pink: [blue, cyan, gold, green, silver]
        case .purple: [blue, cyan, gold, green, silver]
        case .graphite: [blue, violet, pink, gold, green]
        default: [blue, cyan, violet, pink, silver]
        }
        return Scraps(colors: colors, finish: .foil)
    }
}

private struct WidgetPlate: View {
    let dark: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous).fill(dark ? Color(white: 0.12) : .white)
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(dark ? Color.white.opacity(0.12) : Color.black.opacity(0.05), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
    }
}
