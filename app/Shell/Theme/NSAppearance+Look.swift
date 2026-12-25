import AppKit

extension NSAppearance {
    private static let darkNames: Set<Name> = [.darkAqua, .vibrantDark, .accessibilityHighContrastDarkAqua, .accessibilityHighContrastVibrantDark]

    nonisolated var isDark: Bool {
        Self.darkNames.contains(name)
    }
}
