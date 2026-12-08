import Foundation

extension SpotsModel {
    var arrangeRows: [KeyRow] {
        let moves = Arrow.allCases.map { [self] arrow in
            let glyph = arrow == .left ? "⇧ Arrows" : nil
            return KeyRow(arrow.rawValue, command: nil, shift: true, glyph: glyph, words: glyph.map { _ in "Move" }, does: { _ in self.moveSelectedSpot(dx: arrow.dx, dy: arrow.dy) })
        }
        let steps = Arrow.allCases.filter { [self] in !$0.isSide || !sideArrowsEditText }.map { [self] arrow in
            KeyRow(arrow.rawValue, command: nil, shift: false, does: { key in self.moveSelection(dx: arrow.dx, dy: arrow.dy, toEdge: key.isCommand) })
        }
        let rows: [KeyRow] = [
            .any { [self] key in
                guard hasArrangePage else { return nil }
                guard key.name == "escape" || (key.isCommand && key.name == "w") else { return false }
                closeArrangePage()
                return true
            },
            .any { [self] key in
                guard gesture != nil || carry != nil else { return nil }
                if key.name == "escape" {
                    cancelDrag()
                    cancelResize()
                    cancelItemDrag()
                }
                return true
            },
        ] + manageRows + [
            .any { [self] key in openSheet(on: key) ? true : nil },
            .any { [self] key in
                guard key.name == "escape", !key.isCommand, manage.isSearching else { return nil }
                searchManage("")
                return true
            },
        ] + moves + [
            KeyRow("z", command: true, shift: false, does: { [self] _ in undoArrange() }),
        ] + steps
        guard arranging != .full else { return rows }
        return rows + [KeyRow("escape", command: nil, shift: nil, words: "Done", does: { [self] _ in endArranging() }), .any { _ in true }]
    }
}
