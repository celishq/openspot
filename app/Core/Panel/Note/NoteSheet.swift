import Foundation
import Synchronization

public final class NoteSheet: Sendable {
    public static let id = "openspot/note"
    private static let inputPrefix = "input."

    let note: PanelNote
    private let values: Mutex<[String: String]>
    private let end: @Sendable (PanelNote.ID, String) async -> Void

    init(_ note: PanelNote, end: @escaping @Sendable (PanelNote.ID, String) async -> Void) {
        self.note = note
        self.end = end
        let chosen = note.fields.compactMap { field in
            (field.value("value") ?? Self.firstOption(of: field)).map { (PanelNote.name(of: field), $0) }
        }
        values = Mutex(Dictionary(chosen, uniquingKeysWith: { first, _ in first }))
    }

    private static func isList(_ field: TextBlock) -> Bool {
        field.value(BlockKind.typeKey) == "[choice]" || field.value(BlockKind.variantKey) == "list"
    }

    private static func isLabelled(_ field: TextBlock) -> Bool {
        isList(field) || (field.value(BlockKind.typeKey) ?? "text") == "text"
    }

    private static func firstOption(of field: TextBlock) -> String? {
        guard field.value(BlockKind.typeKey) == "choice" else { return nil }
        return SpotPart.options(of: field).first?.id
    }

    var spot: Spot {
        Spot(
            id: Self.id, name: note.sender ?? PanelNote.noSender, url: URL(fileURLWithPath: NSTemporaryDirectory()), kind: .list, symbol: "", triggers: .sheet,
            isFound: false, order: .max, host: .note(self), isOnPanel: false
        ).builtIn()
    }

    func answer(_ arguments: [String], input: String?) async throws -> HostAnswer {
        let names = Set(note.fields.map(PanelNote.name))
        let given = TextBlock.blocks(in: input ?? "").flatMap(\.fields).compactMap { field -> (String, String)? in
            guard field.key.hasPrefix(Self.inputPrefix) else { return nil }
            let name = String(field.key.dropFirst(Self.inputPrefix.count))
            return names.contains(name) ? (name, field.value) : nil
        }
        let now = values.withLock { values in
            for (name, value) in given { values[name] = value }
            return values
        }
        let word = arguments.first ?? ""
        guard note.buttons.contains(where: { $0.id == word }) else { return HostAnswer(frame: frame) }
        if let empty = note.fields.first(where: { $0.flag("required") == true && (now[PanelNote.name(of: $0)] ?? "").allSatisfy(\.isWhitespace) }) {
            throw SpotError.failed(1, "Fill in \(empty.value("title") ?? PanelNote.name(of: empty)) first.")
        }
        await end(note.id, note.answer(pressing: word, values: now))
        return HostAnswer(frame: "")
    }

    var frame: String {
        let values = values.withLock { $0 }
        let own = PanelNote.ownPrefix
        let words = [
            TextBlock("text", own + "title", [("parent", own + "words"), ("class", "font-title"), ("value", note.title)]),
            note.detail.map { TextBlock("text", own + "detail", [("parent", own + "words"), ("class", "font-detail text-secondary"), ("value", $0)]) }
        ].compactMap { $0 }
        let fields = note.fields.flatMap { field -> [TextBlock] in
            let name = PanelNote.name(of: field)
            let kept = field.dropping(["value"], children: []).fields + (values[name].map { [.init(key: "value", value: $0)] } ?? [])
            guard Self.isLabelled(field), let title = field.value("title") else { return [TextBlock(fields: kept)] + field.children }
            let box = own + "field." + name
            return [
                TextBlock("box", box, [("class", "gap-1")]),
                TextBlock("text", own + "label." + name, [("parent", box), ("class", "font-detail text-secondary"), ("value", title)]),
                TextBlock(fields: kept + [.init(key: ViewNode.parentKey, value: box)])
            ] + field.children
        }
        let buttons = note.buttons.map { button in
            TextBlock("button", button.id, [("parent", own + "buttons"), ("title", button.title)] + (button.isMain ? [("class", "bg-accent")] : []))
        }
        let blocks = [RootKey.block([.init(key: "class", value: "gap-section")]), TextBlock("box", own + "words", [("class", "gap-1 pt-1")])] + words + fields
            + [TextBlock("box", own + "buttons", [("class", "grid grid-cols-\(note.buttons.count) gap-inner")])] + buttons
        return blocks.map(\.text).joined(separator: "\n")
    }
}

extension NoteSheet: Equatable {
    public static func == (left: NoteSheet, right: NoteSheet) -> Bool {
        left === right
    }
}
