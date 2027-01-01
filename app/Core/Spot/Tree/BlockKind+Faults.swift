import Foundation

extension BlockKind {
    static let selectableKey = "selectable"
    static let recordingKey = "recording"
    static let loadingKey = "loading"
    static let pinKey = "pin"
    static let shakeKey = "shake"
    static let heading = "heading"
    static let caretKey = "caret"
    static let sharedKeys: Set<String> = [ViewNode.parentKey, ViewNode.classKey]
    private static let selectedKeys: Set<String> = [BlockAct.key, "wait", "close"]
    static let boxKeys: Set<String> = [BoxRole.key, recentsKey, hotkeysKey, opensPeekKey, reorderKey, newKey, selectableKey, BlockAct.key, loadingKey]
    static let itemKeys: Set<String> = [
        "title", "detail", "icon", "color", "badge", "checked", "keywords", pinKey, loadingKey, "hides", "file", "url", "text", "text.file", "app", "placeholder",
        BlockAct.key, "wait", "close", selectableKey, selectedKey, variantKey
    ]
    static let numberKeys: Set<String> = ["title", "detail", "value", Countdown.untilKey, "max", "unit", "display", variantKey, TextBlock.addKey, "keep", "color", selectableKey]
    static let fieldKeys: Set<String> = ["title", "value", typeKey, variantKey, "min", "max", "placeholder", "required", "readonly", caretKey, BlockAct.key, selectableKey]

    static func text(of block: TextBlock) -> SpotPart.Control {
        let value = block.value("value") ?? ""
        let placeholder = block.value("placeholder")
        let isReadOnly = block.flag("readonly") ?? false
        return block.value(typeKey) == "file" && block.value(variantKey) == ViewNode.multiline
            ? .textFile(value, placeholder: placeholder, isReadOnly: isReadOnly)
            : .text(value, placeholder: placeholder, isReadOnly: isReadOnly)
    }

    static func isSelectable(_ block: TextBlock) -> Bool {
        block.fields.first?.key == item.word ? block.flag(selectableKey) != false : block.flag(selectableKey) == true
    }

    static func unknownKeys(of block: TextBlock, kinds: [BlockKind] = all, isApp: Bool = false) -> [String] {
        guard let kind = of(block, in: kinds) ?? holder(of: block), !kind.isOpen else { return [] }
        let isSelectable = isSelectable(block)
        let known = kind.keys.union(sharedKeys).union(isSelectable ? selectedKeys : [])
        let takesRecording = isApp && kind == .hotkey
        var unknown: [String] = []
        for field in block.fields.dropFirst() where !known.contains(field.key) && !unknown.contains(field.key) {
            if isSelectable || kind.presses, field.key.hasPrefix(TextBlock.dataPrefix) { continue }
            if takesRecording, field.key == recordingKey { continue }
            if kind.word == items.word, field.key == "title", block.value(ViewNode.parentKey) != nil { continue }
            if kind == .items, field.key.hasPrefix(ListColumns.prefix) { continue }
            unknown.append(field.key)
        }
        return unknown
    }

    static func unknownKeyFaults(in block: TextBlock, kinds: [BlockKind] = all, isApp: Bool = false) -> [String] {
        let name = block.fields.first?.value ?? ""
        var faults = unknownKeys(of: block, kinds: kinds, isApp: isApp).map { "the part \(name) has an unknown key: \($0)" }
        for child in block.children {
            guard let first = child.fields.first else { continue }
            faults += unknownKeys(of: child, kinds: kinds, isApp: isApp).map { "the \(first.key) \(first.value) of \(name) has an unknown key: \($0)" }
        }
        return faults
    }

    public static func faults(in block: TextBlock, kinds: [BlockKind] = BlockKind.all) -> [String] {
        BlockKind.of(block, in: kinds).map { faults(in: block, kind: $0, kinds: kinds) } ?? []
    }

    static func faults(in block: TextBlock, kind: BlockKind, kinds: [BlockKind] = all, isApp: Bool = false) -> [String] {
        let name = block.fields.first?.value ?? ""
        var faults = kind.isOpen ? [] : unknownKeyFaults(in: block, kinds: kinds.contains(kind) ? kinds : kinds + [kind], isApp: isApp)
        faults += (block.values("color") + block.children.flatMap { $0.values("color") }).filter { !isColor($0) }.map { "the part \(name) needs a color as #rrggbb or accent, good, warn or bad: \($0)" }
        return faults + kind.faults(block)
    }

    @Sendable static func keyFaults(in block: TextBlock) -> [String] {
        guard block.fields.first?.key == button.word, let key = block.value("shortcut"), ActionKey(text: key) == nil else { return [] }
        let name = block.fields.first?.value ?? ""
        return ["the button \(name) has shortcut=\(key), which a button cannot take. Use cmd or shift with a letter, a digit, return, backspace or a comma, or escape"]
    }

    public static func actionFaults(in block: TextBlock) -> [String] {
        let id = block.value("button") ?? ""
        var faults = (block.value("title") == nil ? ["the button \(id) needs a title"] : []) + keyFaults(in: block)
        switch block.value("scope") {
        case nil, CommandAction.Scope.item.rawValue, CommandAction.Scope.spot.rawValue: break
        case let scope?: faults.append("the button \(id) has an unknown scope: \(scope). Use item or spot")
        }
        return faults
    }

    static func placedItemFault(of id: String) -> String {
        "the item \(id) sits outside a list, so it is no row. Print it as text=\(id)"
    }

    static func isColor(_ text: String) -> Bool {
        PartColor(text: text) != nil
    }
}
