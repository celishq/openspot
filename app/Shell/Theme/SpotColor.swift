import AppKit
import OpenspotCore
import SwiftUI

nonisolated struct SpotColor: ShapeStyle, View, Hashable {
    static let clear = SpotColor(dark: .clear, light: .clear)

    private let dark: Color.Resolved
    private let light: Color.Resolved
    private let system: Color?
    private var role: LookColourRole?

    init(dark: NSColor, light: NSColor) {
        if let dark = Self.resolved(dark), let light = Self.resolved(light) {
            self.init(dark: dark, light: light, system: nil)
        } else {
            self.init(system: Color(nsColor: NSColor(name: nil) { SpotTheme.isDark($0) ? dark : light }))
        }
    }

    init(system: Color) {
        self.init(dark: Self.blank, light: Self.blank, system: system)
    }

    private init(dark: Color.Resolved, light: Color.Resolved, system: Color?) {
        self.dark = dark
        self.light = light
        self.system = system
    }

    func resolve(in environment: EnvironmentValues) -> Color.Resolved {
        let isDark = environment.colorScheme == .dark
        let base = system?.resolve(in: environment) ?? (isDark ? dark : light)
        guard let role, let own = environment.spotOwnColours?.colour(role, isDark: isDark), var mine = Self.resolved(own.nsColor) else { return base }
        if role != .background { mine.opacity = base.opacity }
        return mine
    }

    func playing(_ role: LookColourRole) -> SpotColor {
        var next = self
        next.role = role
        return next
    }

    func color(in scheme: ColorScheme, own: SkinColours?) -> Color {
        let isDark = scheme == .dark
        guard let role, let colour = own?.colour(role, isDark: isDark), var mine = Self.resolved(colour.nsColor) else { return color(in: scheme) }
        if system == nil, role != .background { mine.opacity = (isDark ? dark : light).opacity }
        return Color(mine)
    }

    var body: some View {
        Rectangle().fill(self)
    }

    func opacity(_ amount: Double) -> SpotColor {
        if let system { return SpotColor(system: system.opacity(amount)) }
        var dark = dark
        var light = light
        dark.opacity *= Float(amount)
        light.opacity *= Float(amount)
        var next = SpotColor(dark: dark, light: light, system: nil)
        next.role = role
        return next
    }

    func color(in scheme: ColorScheme) -> Color {
        system ?? Color(scheme == .dark ? dark : light)
    }

    func hex(in scheme: ColorScheme) -> String {
        guard let colour = NSColor(color(in: scheme)).usingColorSpace(.sRGB) else { return "currentColor" }
        return String(format: "#%02x%02x%02x", Self.byte(colour.redComponent), Self.byte(colour.greenComponent), Self.byte(colour.blueComponent))
    }

    private static func byte(_ component: CGFloat) -> Int {
        Int((min(max(component, 0), 1) * 255).rounded())
    }

    var color: Color {
        if let system { return system }
        let dark = NSColor(Color(dark))
        let light = NSColor(Color(light))
        return Color(nsColor: NSColor(name: nil) { SpotTheme.isDark($0) ? dark : light })
    }

    private static let blank = Color.Resolved(red: 0, green: 0, blue: 0, opacity: 0)

    private static func resolved(_ color: NSColor) -> Color.Resolved? {
        guard color.type == .componentBased, let color = color.usingColorSpace(.sRGB) else { return nil }
        return Color.Resolved(colorSpace: .sRGB, red: Float(color.redComponent), green: Float(color.greenComponent), blue: Float(color.blueComponent), opacity: Float(color.alphaComponent))
    }
}
