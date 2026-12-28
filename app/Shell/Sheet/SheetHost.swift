import OpenspotCore
import SwiftUI

struct SheetHost: NodeHost, ItemsHost, @MainActor Equatable {
    let model: SpotsModel
    let id: String
    let content: SheetContent
    let isHeld: Bool

    static func == (one: SheetHost, other: SheetHost) -> Bool {
        one.model === other.model && one.id == other.id && !one.isHeld && !other.isHeld
    }

    var isSettled: Bool {
        isHeld || model.transition.isSettled(id)
    }

    private var panel: SheetParts? {
        isHeld ? content.panel : model.runsByID[id]?.panel
    }

    func part(of node: ViewNode) -> SpotPart? {
        isHeld ? node.part : model.runsByID[id]?[part: node.id] ?? node.part
    }

    func nearsEnd() {
        guard !isHeld else { return }
        model.moreRows(in: id)
    }

    func scrolled(toTop: Bool, toEnd: Bool) {
        guard !isHeld else { return }
        model.scrolledRows(in: id, toTop: toTop, toEnd: toEnd)
    }

    func set(_ part: SpotPart, to value: String) {
        model.setPart(part, to: value)
    }

    func textFile(of part: SpotPart) -> TextFile? {
        model.runsByID[id]?.textFiles[part.id]
    }

    func press(_ part: SpotPart) {
        model.pressPart(part)
    }

    func record(_ part: SpotPart) {
        model.toggleRecording(part)
    }

    func focus(_ part: SpotPart) {
        model.focusPart(part)
    }

    func act(of part: SpotPart) -> ScriptCall? {
        content.act(part)
    }

    func run(_ item: SpotItem) {
        model.runItem(item)
    }

    func point(at item: SpotItem?, moved: Bool) {
        guard !isHeld else { return }
        model.point(at: .item(item, of: id, moved: moved))
    }

    func dragOut(_ items: [SpotItem]) {
        model.dragOut(items, of: id)
    }

    func move(_ move: RowMove) {
        guard !isHeld else { return }
        model.moveRow(move, of: id)
    }

    var send: ((String, String) -> Void)? {
        { [content, model] id, value in
            if let part = content.panel?.tree.node(id)?.part { model.setPart(part, to: value) }
        }
    }

    var selectedPart: String? {
        content.selectedPart()
    }

    var recordingPart: String? {
        isHeld ? content.recording : model.recording
    }

    var keys: KeyRecording? {
        isHeld ? content.keys : model.keys
    }

    var nudge: SheetParts.Nudge {
        content.nudge()
    }

    var menuOpening: SheetParts.MenuOpening? {
        content.menuOpening()
    }

    var list: ItemList {
        isHeld ? content.list : model.runsByID[id]?.list ?? ItemList()
    }

    var recordingRow: RowRecording? {
        guard !isHeld, let run = model.recording else { return nil }
        return RowRecording(run: run, words: model.recordingWords, keys: model.keys)
    }

    var tips: SpotsModel? {
        model
    }

    func selectedRow() -> Int {
        content.selection()
    }

    func failure(of run: String) -> String? {
        model.failure(of: run, in: id)
    }

    func refusals(of run: String) -> Int {
        model.refusals(of: run, in: id)
    }

    var rows: [[String]] {
        panel?.rows ?? []
    }

    var answers: Int {
        panel?.answered ?? 0
    }
}
