import AppKit
import OpenspotCore

extension SpotType {
    @MainActor static var sheetHeader: SheetHeader {
        let font = detailMeasure
        let twoLines = titleLine + lineGap + 2 * detailLine
        return SheetHeader(
            width: { ($0 as NSString).size(withAttributes: [.font: font]).width },
            secondLine: max(headerInset(hasDetail: true) + twoLines - headerRow, 0)
        )
    }

    static var headerRow: CGFloat {
        max(SpotTokens.glyph, titleLine + lineGap + detailLine)
    }

    static func headerInset(hasDetail: Bool) -> CGFloat {
        (headerRow - titleLine - (hasDetail ? lineGap + detailLine : 0)) / 2
    }
}
