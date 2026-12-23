import SwiftUI

extension Style {
    /// A widget of macOS, as Reminders draws a list.
    @MainActor static func macos(dark: Bool) -> Style {
        let ink = Color.primary
        return Style(material: AnyView(WidgetPlate(dark: dark)), width: 288, minHeight: 200, insets: EdgeInsets(top: 20, leading: 20, bottom: 16, trailing: 20), titleFont: .system(size: 15, weight: .bold, design: .rounded), font: .systemFont(ofSize: 13), ink: ink, faint: .secondary, tick: .orange, box: .ring, titleInk: .orange, gap: 6, row: 28, pad: 6, isRuled: true, toolInk: .secondary, confetti: confetti, tools: CGSize(width: 13, height: 16), toolRest: 0.7)
    }

    /// Cool metals, across the wheel from the orange of the widget.
    private static let confetti = Scraps(colors: [0x3C7BEA, 0x35B8D6, 0x8C5BE8, 0xE8579A, 0xC9CED6], finish: .foil)
}

private struct WidgetPlate: View {
    let dark: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous).fill(dark ? Color(white: 0.12) : .white)
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(dark ? Color.white.opacity(0.12) : Color.black.opacity(0.05), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
    }
}
