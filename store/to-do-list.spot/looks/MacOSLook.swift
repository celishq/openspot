import SwiftUI

extension Style {
    /// A small window of the Mac.
    @MainActor static func macos(dark: Bool) -> Style {
        Style(material: AnyView(WindowPlate(dark: dark).drawn()), width: 296, minHeight: 200, insets: EdgeInsets(top: 0, leading: 16, bottom: 16, trailing: 16), titleFont: .system(size: 13, weight: .bold), font: .systemFont(ofSize: 13), ink: .primary, faint: .secondary, tick: .blue, box: .square, gap: 9, row: 24, pad: 4, hasTitleBar: true, toolInk: .secondary, confetti: confetti, tools: CGSize(width: 6, height: (Style.titleBar - 26) / 2), toolRest: 0.9)
    }

    /// The height of the title bar.
    static let titleBar: CGFloat = 38

    /// Plain accent colors of the Mac, but the blue of its ticks.
    private static let confetti = Scraps(colors: [0xFEBC2E, 0x28C840, 0xFF9F0A, 0xBF5AF2, 0xFF6482], finish: .paper)
}

private struct WindowPlate: View {
    let dark: Bool

    var body: some View {
        let edge = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(spacing: 0) {
            Color(white: dark ? 0.2 : 0.945).frame(height: Style.titleBar)
            Color(white: dark ? 0.08 : 0.86).frame(height: 0.5)
            Color(white: dark ? 0.13 : 1)
        }
        .clipShape(edge)
        .overlay(edge.strokeBorder(dark ? Color.white.opacity(0.18) : Color.black.opacity(0.14), lineWidth: 0.5))
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 12, y: 8)
    }
}
