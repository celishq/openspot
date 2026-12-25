extension Theme {
    public struct Strength: Hashable, Sendable, ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral {
        public let dark: Double
        public let light: Double

        public init(dark: Double, light: Double) {
            self.dark = dark
            self.light = light
        }

        public init(floatLiteral value: Double) {
            self.init(dark: value, light: value)
        }

        public init(integerLiteral value: Int) {
            self.init(dark: Double(value), light: Double(value))
        }

        public func amount(isDark: Bool) -> Double {
            isDark ? dark : light
        }

        public static func + (one: Strength, other: Strength) -> Strength {
            Strength(dark: one.dark + other.dark, light: one.light + other.light)
        }

        public static func * (one: Strength, other: Strength) -> Strength {
            Strength(dark: one.dark * other.dark, light: one.light * other.light)
        }
    }
}

extension Theme.Colours {
    public func strength(_ part: KeyPath<Theme.Appearance, Double>) -> Theme.Strength {
        Theme.Strength(dark: dark[keyPath: part], light: light[keyPath: part])
    }
}
