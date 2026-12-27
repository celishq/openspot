import OpenspotCore
import SwiftUI

struct FormHost: ItemsHost {
    let model: SpotsModel
    let draft: FormDraft

    var list: ItemList {
        draft.choices ?? ItemList()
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
}
