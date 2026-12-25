import OpenspotCore
import SwiftUI

struct FloatHost: NodeHost, @MainActor Equatable {
    let model: SpotsModel
    let run: SpotRun

    static func == (one: FloatHost, other: FloatHost) -> Bool {
        one.model === other.model && one.run === other.run
    }

    func part(of node: ViewNode) -> SpotPart? {
        run[part: node.id] ?? node.part
    }

    func set(_ part: SpotPart, to value: String) {
        model.set(part, of: run.spot.id, to: value, in: .float(run.spot.id))
    }

    func press(_ part: SpotPart) {
        model.press(part, of: run.spot.id, in: .float(run.spot.id))
    }

    func act(of part: SpotPart) -> ScriptCall? {
        run.act(of: part)
    }

    func run(_ item: SpotItem) {
        guard let entry = model.card(id: run.spot.id) else { return }
        model.pick(item, of: entry, in: .float)
    }

    func point(at item: SpotItem) {
        model.point(at: .floatItem(run.spot.id, item))
    }

    func dragOut(_ items: [SpotItem]) {
        model.dragOut(items, of: run.spot.id)
    }

    var send: ((String, String) -> Void)? {
        { id, value in
            if let part = run.panel?.tree.node(id)?.part { set(part, to: value) }
        }
    }

    var selectedPart: String? {
        run.selectedPart?.id
    }

    var nudge: SheetParts.Nudge {
        run.nudge
    }

    var list: ItemList? {
        run.list
    }

    var selection: (() -> Int)? {
        { [run] in run.selection }
    }

    var rows: [[String]] {
        run.panel?.rows ?? []
    }

    var answers: Int {
        run.panel?.answered ?? 0
    }
}
