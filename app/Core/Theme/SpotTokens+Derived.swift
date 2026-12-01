import Foundation

extension SpotTokens {

    public static var wordsRingSide: CGFloat { glyph * 2 }

    public static var sheetWordsWidth: CGFloat { gridWidth - 2 * padding - 2 * glyph - 2 * wordsGap }

    public static let rimPoint: CGFloat = 1 - 0.5.squareRoot()

    public static let hintKeyInset: CGFloat = hintHeight / 2 + hintPillInset - hintKeyHeight / 2

    public static let hintPillHeight: CGFloat = hintHeight + 2 * hintPillInset

    public static var hintBlock: CGFloat { layout.hintBlock }

    public static var toastRoom: CGFloat { max(toastMargin, 2 * CGFloat(backdrop.shadow)) }

    public static var toastWidest: CGFloat { toastMaxWidth - 2 * toastRoom }

    public static var panelWidth: CGFloat { layout.panelWidth }
    public static var panelFrame: CGRect { CGRect(x: 0, y: 0, width: panelWidth, height: panelHeight) }

    public static var panelHeight: CGFloat { layout.panelHeight }

    public static var sheetMaxHeight: CGFloat { layout.sheetMaxHeight }

    public static var sheetFieldDrop: CGFloat { layout.sheetFieldDrop }

    public static func width(columns: Int) -> CGFloat {
        layout.width(columns: columns)
    }

    public static func height(rows: Int) -> CGFloat {
        layout.height(rows: rows)
    }

    public static func cardPadding(for size: SpotSize, isDrawn: Bool) -> CGFloat {
        isDrawn && size == .small ? controlPadding : padding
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

    public static func rowsHeight(rows: Int, perLine: Int = 1, sections: Int = 0) -> CGFloat {
        let lines = CGFloat(max((rows + perLine - 1) / perLine, 1))
        let line = perLine > 1 ? square(perLine: perLine) : listRow
        return lines * line + (lines - 1) * listRowGap - CGFloat(sections) * (listRow - listSection)
    }

    public static func rowsFit(rows: Int, perLine: Int = 1, sections: Int = 0, in room: CGFloat = listRoom) -> Bool {
        rowsHeight(rows: rows, perLine: perLine, sections: sections) < room
    }

    public static func listHeight(rows: Int, perLine: Int, setsApart: Bool, sections: Int = 0) -> CGFloat {
        rowsHeight(rows: rows, perLine: perLine, sections: sections) + (setsApart ? pinRuleRoom + listRowGap : 0)
    }

    public static func sheetRect(rows: Int, perLine: Int = 1, setsApart: Bool = false, sections: Int = 0, top: SheetTop = .plain) -> CGRect {
        let height = top.rowsTop + listHeight(rows: rows, perLine: perLine, setsApart: setsApart, sections: sections) + padding
        return CGRect(x: halo, y: halo, width: gridWidth, height: min(height, sheetMaxHeight))
    }

    public static func firstScreen(perLine: Int) -> Int {
        let line = perLine > 1 ? square(perLine: perLine) : listRow
        let lines = (listRoom / (line + listRowGap)).rounded(.up)
        return (Int(lines) + 1) * max(perLine, 1)
    }

    public static var windowSize: CGSize { CGSize(width: width(columns: windowColumns) + 2 * padding, height: windowHeight) }

    public static func floatSize(rows: Int, perLine: Int, parts: SheetParts? = nil, setsApart: Bool = false, sections: Int = 0) -> CGSize {
        let content: CGFloat
        if let parts, parts.holdsParts {
            content = parts.height
        } else {
            content = listHeight(rows: rows, perLine: perLine, setsApart: setsApart, sections: sections)
        }
        return CGSize(width: gridWidth, height: min(sheetFieldDrop + content + padding, sheetMaxHeight))
    }

    public static func floatSize(list: ItemList) -> CGSize {
        floatSize(rows: list.lineCount, perLine: list.perLine, setsApart: list.setsApart, sections: list.sectionCount)
    }

    public static func panelRect(_ panel: SheetParts) -> CGRect {
        let field = panel.top.hasField ? SpotTokens.partFieldRoom : 0
        let height = panel.top.fieldY + field + panel.height + padding
        return CGRect(x: halo, y: halo, width: gridWidth, height: min(height, sheetMaxHeight))
    }

    public static func formRect(_ form: ItemForm) -> CGRect {
        if let choice = form.soleChoice { return choiceRect(options: choice.options.count) }
        let height = sheetFieldDrop + formFieldsHeight(form) + formFieldGap + listRow + padding
        return CGRect(x: halo, y: halo, width: gridWidth, height: height)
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
        return CGRect(x: halo, y: halo, width: gridWidth, height: min(height, sheetMaxHeight))
    }

    public static var menuWidth: CGFloat { width(columns: 3) }

    public static func menuHeight(rows: Int) -> CGFloat {
        CGFloat(rows) * menuRow + CGFloat(max(rows - 1, 0)) * menuRowGap + 2 * menuPadding
    }

    public static func contentHeight(gridHeight: CGFloat) -> CGFloat {
        let cards = gridHeight > 0 ? rowGap + gridHeight : 0
        return min(2 * halo + cell + cards + hintBlock, panelHeight)
    }

    static func corner(for size: SpotSize) -> CGFloat {
        layout.corner(for: size)
    }

    public static var gridTop: CGFloat { layout.gridTop }

    public static func gridOrigin(scrollOffset: CGFloat = 0) -> CGPoint {
        CGPoint(x: halo, y: gridTop - scrollOffset)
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
    public static var playgroundTopIdeal: CGFloat { panelHeight + 120 }
    public static var playgroundStageWidth: CGFloat { gridWidth + 2 * padding }

    public static func chopRadius(side: CGFloat) -> CGFloat { side * chopTileRadius / chopTile }
}
