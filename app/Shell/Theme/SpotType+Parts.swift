import OpenspotCore
import SwiftUI

extension SpotType {
    static let leastValueScale: CGFloat = 0.6
    static let leastWordsScale: CGFloat = 0.7
    static let fitScaleStep: CGFloat = 0.05
    static let fitLineSlack: CGFloat = 0.5
    static let fitScales = Array(stride(from: 1, to: leastValueScale, by: -fitScaleStep)) + [leastValueScale]
    static let leastViewScale: CGFloat = 0.5
    static let leastNumberScale: CGFloat = 0.5
    static let leastBigNumberScale: CGFloat = 0.2
    static let leastDisplayScale: CGFloat = 0.1
    static let slotNumberSize: CGFloat = 28
    static let slotNumberShare: CGFloat = 0.8
    static let roundSymbolShare: CGFloat = 0.32
    static let roundSymbolLeast: CGFloat = 10
    static let itemGlyphShare = 0.8
    static let itemSymbolShare: CGFloat = 0.7

    static let markdownGap = Font.system(size: 6)

    static var markdownStrong: Font { .system(size: bodySize, weight: .semibold) }
    static var markdownCode: Font { .system(size: bodySize - 1, design: .monospaced) }

    static func markdownHeading(_ level: Int) -> Font {
        switch level {
        case 1: .system(size: bodySize + SpotTokens.markdownHeadingRise(level), weight: .bold)
        case 2: .system(size: bodySize + SpotTokens.markdownHeadingRise(level), weight: .semibold)
        default: markdownStrong
        }
    }

    static func slotNumber(size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }

    static func roundSymbol(side: CGFloat) -> Font {
        .system(size: max(side * roundSymbolShare, roundSymbolLeast), weight: .semibold)
    }

    static func itemGlyph(side: CGFloat) -> Font {
        .system(size: side * itemGlyphShare)
    }

    static func itemSymbol(side: CGFloat) -> Font {
        .system(size: side * itemSymbolShare, weight: .medium)
    }
}
