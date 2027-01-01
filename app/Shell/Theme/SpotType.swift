import AppKit
import OpenspotCore
import SwiftUI

enum SpotType {
    struct Faces {
        let sizes: Theme.TypeSizes
        let title: Font
        let body: Font
        let detail: Font
        let input: Font
        let titleMeasure: NSFont
        let bodyMeasure: NSFont
        let detailMeasure: NSFont
        let inputMeasure: NSFont

        init(_ sizes: Theme.TypeSizes) {
            self.sizes = sizes
            title = Self.font(\.title, of: sizes)
            body = Self.font(\.body, of: sizes)
            detail = Self.font(\.detail, of: sizes)
            input = Self.font(\.input, of: sizes)
            titleMeasure = NSFont.systemFont(ofSize: sizes.title, weight: .medium)
            bodyMeasure = NSFont.systemFont(ofSize: sizes.body)
            detailMeasure = NSFont.systemFont(ofSize: sizes.detail)
            inputMeasure = NSFont.systemFont(ofSize: sizes.input)
        }

        static func font(_ part: KeyPath<Theme.TypeSizes, Double>, of sizes: Theme.TypeSizes) -> Font {
            part == \.title ? Font.system(size: sizes.title, weight: .medium) : Font.system(size: sizes[keyPath: part])
        }
    }

    nonisolated(unsafe) private static var faces = Faces(Theme.TypeSizes())
    nonisolated(unsafe) static let builtIn = Faces(Theme.TypeSizes())

    static func take(_ sizes: Theme.TypeSizes) {
        if sizes != faces.sizes { faces = Faces(sizes) }
    }

    static func face(_ part: KeyPath<Theme.TypeSizes, Double>) -> Font {
        Faces.font(part, of: faces.sizes)
    }

    static let toastCountdown = Font.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit()

    static func toastMark(_ side: CGFloat) -> Font {
        Font.system(size: side * SpotTokens.toastSymbolScale, weight: .medium)
    }

    static var bodySize: CGFloat { faces.sizes.body }
    static var title: Font { faces.title }
    static var body: Font { faces.body }
    static var detail: Font { faces.detail }
    static var tightCell: Font { .system(size: bodySize * SpotTokens.tableTightScale) }
    @MainActor static var titleMeasure: NSFont { faces.titleMeasure }
    @MainActor static var bodyMeasure: NSFont { faces.bodyMeasure }
    @MainActor static var detailMeasure: NSFont { faces.detailMeasure }
    @MainActor static var inputMeasure: NSFont { faces.inputMeasure }
    static var input: Font { faces.input }
    static let pageSecret = Font.body.monospaced()
    @MainActor static var pageSecretMeasure: NSFont { .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular) }
    static let keycapSymbol = Font.system(size: 22, weight: .medium)
    static let keycapKey = Font.system(size: 17, weight: .medium)
    static let keycapName = Font.system(size: 9, weight: .medium)
    static let action = Font.system(size: 11, weight: .medium)
    static let metric = Font.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit()
    static let heading = Font.system(size: SpotTokens.headingFace, weight: .bold)
    static let lead = Font.system(size: SpotTokens.leadFace)
    static let display = Font.system(size: SpotTokens.displayFace, weight: .light).monospacedDigit()
    static let accountKey = Font.system(size: 15)
    static let sharedDocument = Font.system(size: 64, weight: .ultraLight)
    static let sharedGlyph = Font.system(size: 22, weight: .medium)
    static let value = Font.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit()
    static let controlValue = Font.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit()
    static let menuBar = Font.system(size: 13, weight: .medium).monospacedDigit()
    static let small = Font.system(size: 10, weight: .medium)
    static let smallLine: CGFloat = 13
    static let strong = Font.system(size: 13, weight: .semibold)
    static let glyph = Font.system(size: 17, weight: .semibold)
    static let mark = Font.system(size: 9, weight: .semibold)
    static func attachmentBadge(on side: CGFloat) -> Font { Font.system(size: SpotTokens.badgeGlyph(on: side), weight: .medium) }
    static func attachmentTile(on side: CGFloat) -> Font { Font.system(size: SpotTokens.attachmentSymbol * SpotTokens.cardScale(on: side), weight: .medium) }
    static let code = Font.system(size: 12, design: .monospaced)
    static let timelineValue = Font.system(size: 26, weight: .semibold)
    static let timelineValueMedium = Font.system(size: 19, weight: .medium)
    static let timelineValueLong = Font.system(size: 14)
    static let timelineCode = Font.system(size: 20, design: .monospaced)
    static let timelineCodeLong = Font.system(size: 13, design: .monospaced)
    @MainActor static let codeText = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
    @MainActor static let codeHead = NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
    @MainActor static let codeNumber = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular)
    static let chevron = Font.system(size: 12, weight: .semibold)
    static let cornerMark = Font.system(size: 10, weight: .bold)
    static let cornerFault = Font.system(size: 10, weight: .semibold)
    static let cornerWord = Font.system(size: 10, weight: .semibold)
    static let number = Font.system(size: 24, weight: .semibold, design: .rounded).monospacedDigit()
    static let lineGap: CGFloat = 1
    static let barLineGap: CGFloat = lineGap + 2
    static let ringValue = Font.system(size: 20, weight: .semibold, design: .rounded).monospacedDigit()
    static var titleLine: CGFloat { faces.sizes.title + 3 }
    static var detailLine: CGFloat { faces.sizes.detail + 3 }
    static var inputLine: CGFloat { faces.sizes.input + 4 }
}
