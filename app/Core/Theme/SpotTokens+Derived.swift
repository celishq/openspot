import Foundation

extension SpotTokens {

    public static var wordsRingSide: CGFloat { glyph * 2 }


    public static var sheetWordsWidth: CGFloat { panelWidth - 2 * padding - 2 * glyph - 2 * wordsGap }

    public static let rimPoint: CGFloat = 1 - 0.5.squareRoot()

    public static let hintKeyInset: CGFloat = hintHeight / 2 + hintPillInset - hintKeyHeight / 2

    public static let hintPillHeight: CGFloat = hintHeight + 2 * hintPillInset

    public static var hintBlock: CGFloat { layout.hintBlock }

    public static var toastRoom: CGFloat { max(toastMargin, 2 * CGFloat(backdrop.shadow)) }

    public static var toastWidest: CGFloat { toastMaxWidth - 2 * toastRoom }

    public static var windowWidth: CGFloat { layout.windowWidth }
    public static var windowFrame: CGRect { CGRect(x: 0, y: 0, width: windowWidth, height: windowHeight) }

    public static var windowHeight: CGFloat { layout.windowHeight }

    public static var sheetMaxHeight: CGFloat { layout.sheetMaxHeight }

    public static var sheetFieldDrop: CGFloat { layout.sheetFieldDrop }

    public static func width(columns: Int) -> CGFloat {
        layout.width(columns: columns)
    }

    public static func height(rows: Int) -> CGFloat {
        layout.height(rows: rows)
    }

    public static func pictureSide(in room: CGSize) -> CGFloat {
        let fit = min(room.width, room.height)
        return min(fit, room.height <= listRow ? listIconSize : fit * pictureShare)
    }

    public static var sheetRowsTop: CGFloat { layout.sheetRowsTop }

    public static func square(perLine: Int) -> CGFloat {
        (partsWidth - listRowGap * CGFloat(perLine - 1)) / CGFloat(perLine)
    }

    public static var listSection: CGFloat { listRow * listSectionShare }

    public static var listRoom: CGFloat { sheetMaxHeight - sheetRowsTop - padding }

    public static func sheetRect(_ lines: ListLines = .none, top: SheetTop = .plain) -> CGRect {
        let height = top.rowsTop + lines.height + padding
        return CGRect(x: halo, y: halo, width: panelWidth, height: min(height, sheetMaxHeight))
    }

    public static func firstScreen(perLine: Int) -> Int {
        let line = perLine > 1 ? square(perLine: perLine) : listRow
        let lines = (listRoom / (line + listRowGap)).rounded(.up)
        return (Int(lines) + 1) * max(perLine, 1)
    }

    public static var windowSize: CGSize { CGSize(width: width(columns: windowColumns) + 2 * padding, height: sheetWindowHeight) }

    public static func floatSize(_ lines: ListLines, parts: SheetParts? = nil) -> CGSize {
        let content = parts.flatMap { $0.holdsParts ? $0.height : nil } ?? lines.height
        return CGSize(width: panelWidth, height: min(sheetFieldDrop + content + padding, sheetMaxHeight))
    }

    public static func panelRect(_ panel: SheetParts) -> CGRect {
        let field = panel.top.hasField ? SpotTokens.partFieldRoom : 0
        let height = panel.top.fieldY + field + panel.height + padding
        return CGRect(x: halo, y: halo, width: panelWidth, height: min(height, sheetMaxHeight))
    }

    public static func formRect(_ form: ItemForm) -> CGRect {
        let height = sheetFieldDrop + formFieldsHeight(form) + formFieldGap + listRow + padding
        return CGRect(x: halo, y: halo, width: panelWidth, height: height)
    }

    public static func formFieldsHeight(_ form: ItemForm) -> CGFloat {
        let fields = form.fields.reduce(CGFloat(0)) { sum, field in
            sum + formLabelHeight + formLabelGap + (field.type == .multiline ? formTextHeight : listRow)
        }
        let gaps = CGFloat(max(form.fields.count - 1, 0)) * formFieldGap
        let room = sheetMaxHeight - sheetFieldDrop - formFieldGap - listRow - padding
        return min(fields + gaps, room)
    }

    public static func choiceRect(options: Int) -> CGRect {
        let rows = CGFloat(max(options, 1))
        let height = sheetRowsTop + rows * listRow + (rows - 1) * listRowGap + padding
        return CGRect(x: halo, y: halo, width: panelWidth, height: min(height, sheetMaxHeight))
    }

    public static var menuWidth: CGFloat { width(columns: 3) }

    public static func menuHeight(rows: Int) -> CGFloat {
        CGFloat(rows) * menuRow + CGFloat(max(rows - 1, 0)) * menuRowGap + 2 * menuPadding
    }

    public static func contentHeight(panelHeight: CGFloat, room: CGFloat) -> CGFloat {
        let cards = panelHeight > 0 ? rowGap + panelHeight : 0
        return min(2 * halo + cell + room + cards + hintBlock, windowHeight)
    }

    static func corner(for size: SpotSize) -> CGFloat {
        layout.corner(for: size)
    }

    public static var panelTop: CGFloat { layout.panelTop }

    public static func panelOrigin(scrollOffset: CGFloat = 0) -> CGPoint {
        CGPoint(x: halo, y: panelTop - scrollOffset)
    }

    public static var menuTextInset: CGFloat { padding - menuPadding + 4 }
    public static var wordsGap: CGFloat { layout.wordsGap }
    public static var formInset: CGFloat { padding - 5 }
    public static var arrowRowInset: CGFloat { padding - 6 }


    public static func toastIconSide(hasDetail: Bool) -> CGFloat {
        let title = CGFloat(layout.type.title) + textLeading
        let text = hasDetail ? title + textLineGap + CGFloat(layout.type.detail) + textLeading : title
        return text + 2 * (toastPaddingY - toastIconInset)
    }

    public static func chopRadius(side: CGFloat) -> CGFloat { side * chopTileRadius / chopTile }
}
