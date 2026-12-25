import SwiftUI
import XCTest
@testable import OpenspotCore

@MainActor
final class SpotStrengthTests: XCTestCase {
    private static let parts: [KeyPath<Theme.Appearance, Double>] = [\.secondary, \.menuDim, \.fill, \.disc, \.chip, \.selected, \.track, \.control]

    private func opacity(of colour: SpotColor, in scheme: ColorScheme) -> Double {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        return Double(colour.resolve(in: environment).opacity)
    }

    private func drawnOpacity(of colour: SpotColor, in scheme: ColorScheme) -> Double {
        var opacity = 0.0
        NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance {
            opacity = NSColor(colour.color).usingColorSpace(.sRGB).map { Double($0.alphaComponent) } ?? -1
        }
        return opacity
    }

    func testAColourTakesTheStrengthOfTheLookItIsDrawnIn() {
        let colours = Theme.Colours()
        let palette = SpotPalette(colours)
        for part in Self.parts {
            for (scheme, look) in [(ColorScheme.dark, colours.dark), (.light, colours.light)] {
                let strength = look[keyPath: part]
                for colour in [palette.ink, palette.accent] {
                    let faded = colour.opacity(colours.strength(part))
                    XCTAssertEqual(opacity(of: faded, in: scheme), strength, accuracy: 0.001, "\(part) \(scheme)")
                    XCTAssertEqual(drawnOpacity(of: faded, in: scheme), strength, accuracy: 0.001, "\(part) \(scheme) drawn")
                }
            }
        }
    }

    func testThePaletteTakesEachStrengthFromBothLooks() {
        let colours = Theme.Colours()
        let palette = SpotPalette(colours)

        let strengths = [palette.secondary, palette.menuDim, palette.fill, palette.disc, palette.chip, palette.selected, palette.track, palette.control]

        XCTAssertEqual(strengths, Self.parts.map(colours.strength))
        XCTAssertEqual(palette.fill, Theme.Strength(dark: colours.dark.fill, light: colours.light.fill))
        XCTAssertNotEqual(palette.fill.dark, palette.fill.light)
    }
}
