import OpenspotCore
import SwiftUI

@MainActor
protocol NodeHost {
    func part(of node: ViewNode) -> SpotPart?
    func set(_ part: SpotPart, to value: String)
    func press(_ part: SpotPart)
    func record(_ part: SpotPart)
    func focus(_ part: SpotPart)
    func act(of part: SpotPart) -> ScriptCall?
    func setCardPart(_ id: String, to value: String)
    func pressCardPart(_ id: String)
    func isSelected(_ node: ViewNode, in tree: ViewTree) -> Bool
    func selectedRun() -> String?
    var send: ((String, String) -> Void)? { get }
    var selectedPart: String? { get }
    var recordingPart: String? { get }
    var keys: KeyRecording? { get }
    var nudge: SheetParts.Nudge { get }
    var menuOpening: SheetParts.MenuOpening? { get }
    var items: (any ItemsHost)? { get }
    var rows: [[String]] { get }
    var answers: Int { get }
    var isSettled: Bool { get }
    var stackPage: Int { get }
    var showsCardKeys: Bool { get }
    func isSame(as other: any NodeHost) -> Bool
}

extension NodeHost {
    func part(of node: ViewNode) -> SpotPart? { node.part }
    func set(_ part: SpotPart, to value: String) {}
    func press(_ part: SpotPart) {}
    func record(_ part: SpotPart) {}
    func focus(_ part: SpotPart) {}
    func act(of part: SpotPart) -> ScriptCall? { nil }
    func setCardPart(_ id: String, to value: String) {}
    func pressCardPart(_ id: String) {}
    func isSelected(_ node: ViewNode, in tree: ViewTree) -> Bool { tree.isSelected(node) { selectedPart } }
    func selectedRun() -> String? { items.flatMap { $0.list.run(at: $0.selectedRow()) } }
    var send: ((String, String) -> Void)? { nil }
    var selectedPart: String? { nil }
    var recordingPart: String? { nil }
    var keys: KeyRecording? { nil }
    var nudge: SheetParts.Nudge { .rest }
    var menuOpening: SheetParts.MenuOpening? { nil }
    var items: (any ItemsHost)? { nil }
    var rows: [[String]] { [] }
    var answers: Int { 0 }
    var isSettled: Bool { true }
    var stackPage: Int { 0 }
    var showsCardKeys: Bool { false }
    func isSame(as other: any NodeHost) -> Bool { false }
}

extension NodeHost where Self: Equatable {
    func isSame(as other: any NodeHost) -> Bool {
        (other as? Self) == self
    }
}

extension NodeHost where Self: ItemsHost {
    var items: (any ItemsHost)? { self }
}
