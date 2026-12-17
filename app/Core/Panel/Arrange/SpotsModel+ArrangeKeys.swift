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
            hubPageRow,
            .any { [self] key in
                guard gesture != nil || carry != nil else { return nil }
                if key.name == "escape" {
                    cancelDrag()
                    cancelResize()
                    cancelItemDrag()
                }
                return true
            },
        ] + hubRows + [
            .any { [self] key in openSheet(on: key) ? true : nil },
            .any { [self] key in
                guard key.name == "escape" else { return nil }
                return stepOutOfLook() ? true : nil
            },
        ] + moves + [
            KeyRow("z", command: true, shift: false, act: { [self] _ in
                guard !isHubOpen else { return nil }
                undoArrange()
                return true
            }),
        ] + steps
        guard !isHubOpen else { return rows }
        return rows + [KeyRow("escape", command: nil, shift: nil, words: "Done", does: { [self] _ in endArranging() }), .any { _ in true }]
    }
}
