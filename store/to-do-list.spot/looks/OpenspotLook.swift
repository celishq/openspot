import SwiftUI

extension Style {
    /// Glass, as the panel of Openspot.
    @MainActor static func openspot(dark: Bool) -> Style {
        let ink = dark ? Color.white : Color(red: 0.11, green: 0.11, blue: 0.11)
        let glass = Color.clear.glassEffect(.regular.tint(dark ? Color.black.opacity(0.35) : Color.white.opacity(0.3)), in: .rect(cornerRadius: 26, style: .continuous))
        return Style(material: AnyView(glass), width: 280, minHeight: 200, insets: EdgeInsets(top: 20, leading: 20, bottom: 16, trailing: 20), titleFont: .system(size: 13, weight: .semibold), font: .systemFont(ofSize: 13, weight: .medium), ink: ink, faint: ink.opacity(0.5), tick: ink, box: .disc, gap: 14, row: 28, pad: 6, chrome: 120, hasMeter: true, confetti: confetti, tools: CGSize(width: 13, height: 15))
    }

    /// Pale metals, since glass has no colour of its own to answer.
    private static let confetti = Scraps(colors: [0xC9CED6, 0x8FA9CC, 0x9A86DC, 0xE2C27A, 0xE6A5BB], finish: .foil)
}
