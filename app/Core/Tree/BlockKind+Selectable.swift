import Foundation

extension BlockKind {
    static let selectableKey = "selectable"
    static let pressKeys: Set<String> = [PeekAct.key, ItemKey.wait.rawValue]

    static func isSelectable(_ block: TextBlock) -> Bool {
        block.fields.first?.key == item.word ? block.flag(selectableKey) != false : block.flag(selectableKey) == true
    }
}
