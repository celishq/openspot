import AppKit
import OpenspotCore
import SwiftUI

nonisolated struct SpotColor: ShapeStyle, View, Hashable {
    static let clear = SpotColor(dark: .clear, light: .clear)

    private let dark: Color.Resolved
    private let light: Color.Resolved
    private let system: Color?
    private let strength: Theme.Strength

    init(dark: NSColor, light: NSColor) {
        if let dark = Self.resolved(dark), let light = Self.resolved(light) {
            self.init(dark: dark, light: light, system: nil)
        } else {
            self.init(system: Color(nsColor: NSColor(name: nil) { $0.isDark ? dark : light }))
        }
    }

    init(system: Color, strength: Theme.Strength = 1) {
        self.init(dark: Self.blank, light: Self.blank, system: system, strength: strength)
    }

    private init(dark: Color.Resolved, light: Color.Resolved, system: Color?, strength: Theme.Strength = 1) {
        self.dark = dark
        self.light = light
        self.system = system
        self.strength = strength
    }

    func resolve(in environment: EnvironmentValues) -> Color.Resolved {
        let isDark = environment.colorScheme == .dark
        if let system { return shown(system, isDark: isDark).resolve(in: environment) }
        return isDark ? dark : light
    }

    var body: some View {
        Rectangle().fill(self)
    }

    func opacity(_ amount: Double) -> SpotColor {
        opacity(Theme.Strength(dark: amount, light: amount))
    }

    func opacity(_ amount: Theme.Strength) -> SpotColor {
        if let system { return SpotColor(system: system, strength: strength * amount) }
        var dark = dark
        var light = light
        dark.opacity *= Float(amount.dark)
        light.opacity *= Float(amount.light)
        return SpotColor(dark: dark, light: light, system: nil)
    }

    func color(in scheme: ColorScheme) -> Color {
        system.map { shown($0, isDark: scheme == .dark) } ?? Color(scheme == .dark ? dark : light)
    }

    private func shown(_ system: Color, isDark: Bool) -> Color {
        let amount = strength.amount(isDark: isDark)
        return amount == 1 ? system : system.opacity(amount)
    }

    func hex(in scheme: ColorScheme) -> String {
        guard let colour = NSColor(color(in: scheme)).usingColorSpace(.sRGB) else { return "currentColor" }
        return String(format: "#%02x%02x%02x", Self.byte(colour.redComponent), Self.byte(colour.greenComponent), Self.byte(colour.blueComponent))
    }

    private static func byte(_ component: CGFloat) -> Int {
        Int((min(max(component, 0), 1) * 255).rounded())
    }

    var color: Color {
        if let system, strength.dark == strength.light { return shown(system, isDark: true) }
        let dark = NSColor(color(in: .dark))
        let light = NSColor(color(in: .light))
        return Color(nsColor: NSColor(name: nil) { $0.isDark ? dark : light })
    }

    private static let blank = Color.Resolved(red: 0, green: 0, blue: 0, opacity: 0)

    private static func resolved(_ color: NSColor) -> Color.Resolved? {
        guard color.type == .componentBased, let color = color.usingColorSpace(.sRGB) else { return nil }
        return Color.Resolved(colorSpace: .sRGB, red: Float(color.redComponent), green: Float(color.greenComponent), blue: Float(color.blueComponent), opacity: Float(color.alphaComponent))
    }
}
