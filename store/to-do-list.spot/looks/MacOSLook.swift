import SwiftUI

extension Style {
    /// A widget of macOS, as Reminders draws a list.
    @MainActor static func macos(dark: Bool) -> Style {
        let ink = Color.primary
        return Style(material: AnyView(WidgetPlate(dark: dark)), width: 288, minHeight: 240, insets: EdgeInsets(top: 16, leading: 16, bottom: 14, trailing: 16), titleFont: .system(size: 15, weight: .bold, design: .rounded), font: .system(size: 13), ink: ink, faint: .secondary, tick: .orange, box: .ring, titleInk: .orange, gap: 6, row: 29, pad: 6.5, count: .left, isRuled: true, toolRest: 0)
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
