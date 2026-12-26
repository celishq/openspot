import OpenspotCore
import SwiftUI

struct SampleHost: NodeHost, ItemsHost {
    let sheet: StillSheet
    var picked: Int?
    var onSet: (SpotPart, String) -> Void = { _, _ in }
    var onPress: (SpotPart) -> Void = { _ in }
    var onPick: (SpotItem) -> Void = { _ in }

    func set(_ part: SpotPart, to value: String) {
        onSet(part, value)
    }

    func press(_ part: SpotPart) {
        onPress(part)
    }

    var send: ((String, String) -> Void)? {
        { [panel = sheet.panel, onSet] id, value in
            if let part = panel.tree.node(id)?.part { onSet(part, value) }
        }
    }

    var selectedPart: String? {
        sheet.panel.selectedPart?.id
    }

    var rows: [[String]] {
        sheet.panel.rows
    }

    var answers: Int {
        sheet.panel.answered
    }

    var list: ItemList {
        sheet.list
    }

    var recordingRow: RowRecording? {
        nil
    }

    var tips: SpotsModel? {
        nil
    }

    func selectedRow() -> Int {
        picked ?? sheet.list.selected
    }

    func run(_ item: SpotItem) {
        onPick(item)
    }

    func point(at item: SpotItem?, moved: Bool) {
        if moved, let item { onPick(item) }
    }

    func move(_ move: RowMove) {}

    func dragOut(_ items: [SpotItem]) {}

    func nearsEnd() {}

    func scrolled(toTop: Bool, toEnd: Bool) {}

    func failure(of run: String) -> String? {
        nil
    }

    func refusals(of run: String) -> Int {
        0
    }
}
