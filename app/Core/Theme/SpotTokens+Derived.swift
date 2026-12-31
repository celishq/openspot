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
    public static var sevenRowFrame: CGRect { CGRect(x: 0, y: 0, width: windowWidth, height: sevenRowHeight) }

    public static var sevenRowHeight: CGFloat { layout.sevenRowHeight }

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

    public static func sheetRect(_ lines: ListLines = .none, parts: SheetParts? = nil, top: SheetTop = .plain) -> CGRect {
        let content = parts.flatMap { $0.holdsParts ? $0.height : nil } ?? lines.height
        let height = top.contentTop + content + padding
        return CGRect(x: halo, y: halo, width: panelWidth, height: min(height, sheetMaxHeight))
    }

    public static func firstScreen(perLine: Int) -> Int {
        let line = perLine > 1 ? square(perLine: perLine) : listRow
        let lines = (listRoom / (line + listRowGap)).rounded(.up)
        return (Int(lines) + 1) * max(perLine, 1)
    }


    public static func formRect(_ form: ItemForm, filesHeight: CGFloat = 0) -> CGRect {
        let height = sheetFieldDrop + formFieldsHeight(form, filesHeight: filesHeight) + formFieldGap + listRow + padding
        return CGRect(x: halo, y: halo, width: panelWidth, height: height)
    }

    public static func formFieldsHeight(_ form: ItemForm, filesHeight: CGFloat = 0) -> CGFloat {
        let fields = form.fields.reduce(CGFloat(0)) { sum, field in
            sum + formLabelHeight + formLabelGap + (field.type == .multiline ? formTextHeight : listRow)
        }
        let gaps = CGFloat(max(form.fields.count - 1, 0)) * formFieldGap
        let room = sheetMaxHeight - sheetFieldDrop - formFieldGap - listRow - padding
        return min(fields + gaps + filesHeight, room)
    }

    public static func formFileHeight(_ file: FormFile) -> CGFloat {
        guard let failure = file.failure else { return listRow }
        let room = panelWidth - 4 * padding - 2 * partSymbolWidth - 2 * hintGroupGap
        return listRow + CGFloat(ViewTree.lines(ofDetail: failure, in: room) - 1) * (CGFloat(layout.type.detail) + textLeading)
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

    static func corner(for size: SpotSize) -> CGFloat {
        layout.corner(for: size)
    }

    public static var panelTop: CGFloat { layout.panelTop }

    public static func panelOrigin(scrollOffset: CGFloat = 0) -> CGPoint {
        CGPoint(x: halo, y: panelTop - scrollOffset)
    }

    public static var menuTextInset: CGFloat { padding - menuPadding + 4 }
    public static var wordsGap: CGFloat { layout.wordsGap }
    public static var rowTextLeft: CGFloat { padding + listIconSize + wordsGap }
    public static var cardTextLeft: CGFloat { padding + glyph + wordsGap }
    public static var formInset: CGFloat { padding - 5 }
    public static var arrowRowInset: CGFloat { padding - 6 }


    public static func toastIconSide(hasDetail: Bool) -> CGFloat {
        let title = CGFloat(layout.type.title) + textLeading
        let text = hasDetail ? title + textLineGap + CGFloat(layout.type.detail) + textLeading : title
        return text + 2 * (toastPaddingY - toastIconInset)
    }

    public static func chopRadius(side: CGFloat) -> CGFloat { side * chopTileRadius / chopTile }
}
