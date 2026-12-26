import OpenspotCore
import SwiftUI

struct FormHost: ItemsHost {
    let model: SpotsModel
    let draft: FormDraft

    var list: ItemList {
        draft.choices ?? ItemList()
    }

    var recordingRow: RowRecording? {
        nil
    }

    var tips: SpotsModel? {
        nil
    }

    func selectedRow() -> Int {
        model.form?.draft.choices?.selected ?? 0
    }

    func run(_ item: SpotItem) {
        model.chooseFormOption(item)
    }

    func point(at item: SpotItem?, moved: Bool) {
        if moved, let item { model.point(at: .option(item)) }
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
