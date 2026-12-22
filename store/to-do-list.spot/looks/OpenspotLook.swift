import SwiftUI

extension Style {
    /// Glass, as the panel of Openspot.
    @MainActor static func openspot(dark: Bool) -> Style {
        let ink = dark ? Color.white : Color(red: 0.11, green: 0.11, blue: 0.11)
        let glass = Color.clear.glassEffect(.regular.tint(dark ? Color.black.opacity(0.35) : Color.white.opacity(0.3)), in: .rect(cornerRadius: 26, style: .continuous))
        return Style(material: AnyView(glass), width: 280, minHeight: 200, insets: EdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18), titleFont: .system(size: 11, weight: .semibold), font: .system(size: 13, weight: .medium), ink: ink, faint: ink.opacity(0.5), tick: ink, box: .disc, titleInk: ink.opacity(0.65), gap: 12, row: 24, pad: 4, count: .meter)
    }
}
