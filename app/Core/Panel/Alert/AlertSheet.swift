import Foundation
import Synchronization

public final class AlertSheet: Sendable {
    public static let id = "openspot/alert"
    private static let inputPrefix = "input."

    let alert: PanelAlert
    private let values: Mutex<[String: String]>
    private let end: @Sendable (PanelAlert.ID, String) async -> Void

    init(_ alert: PanelAlert, end: @escaping @Sendable (PanelAlert.ID, String) async -> Void) {
        self.alert = alert
        self.end = end
        let chosen = alert.fields.compactMap { field in
            (field.value("value") ?? Self.firstOption(of: field)).map { (PanelAlert.name(of: field), $0) }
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
            id: Self.id, name: alert.sender ?? "Alert", url: URL(fileURLWithPath: NSTemporaryDirectory()), kind: .list, symbol: "", triggers: .sheet,
            isFound: false, order: .max, host: .alert(self), isOnPanel: false
        ).builtIn()
    }

    func answer(_ arguments: [String], input: String?) async throws -> HostAnswer {
        let names = Set(alert.fields.map(PanelAlert.name))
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
        guard alert.buttons.contains(where: { $0.id == word }) else { return HostAnswer(frame: frame) }
        if let empty = alert.fields.first(where: { $0.flag("required") == true && (now[PanelAlert.name(of: $0)] ?? "").allSatisfy(\.isWhitespace) }) {
            throw SpotError.failed(1, "Fill in \(empty.value("title") ?? PanelAlert.name(of: empty)) first.")
        }
        await end(alert.id, alert.answer(pressing: word, values: now))
        return HostAnswer(frame: "")
    }

    var frame: String {
        let values = values.withLock { $0 }
        let own = PanelAlert.ownPrefix
        let words = AlertFace.words(title: alert.title, detail: alert.detail, in: own + "words")
        let fields = alert.fields.flatMap { field -> [TextBlock] in
            let name = PanelAlert.name(of: field)
            let kept = field.dropping(["value"], children: []).fields + (values[name].map { [.init(key: "value", value: $0)] } ?? [])
            guard Self.isLabelled(field), let title = field.value("title") else { return [TextBlock(fields: kept)] + field.children }
            let box = own + "field." + name
            return [
                TextBlock("box", box, [("class", "gap-1")]),
                TextBlock("text", own + "label." + name, [("parent", box), ("class", "font-detail text-secondary"), ("value", title)]),
                TextBlock(fields: kept + [.init(key: ViewNode.parentKey, value: box)])
            ] + field.children
        }
        let buttons = alert.buttons.map { button in
            TextBlock("button", button.id, [("parent", own + "buttons"), ("title", button.title)] + (button.isMain ? [("class", "bg-accent")] : []))
        }
        let blocks = [RootKey.block([.init(key: "class", value: "gap-section")]), TextBlock("box", own + "words", [("class", "gap-1 pt-1")])] + words + alert.blocks + fields
            + [TextBlock("box", own + "buttons", [("class", "grid grid-cols-\(alert.buttons.count) gap-inner")])] + buttons
        return blocks.map(\.text).joined(separator: "\n")
    }
}

extension AlertSheet: Equatable {
    public static func == (left: AlertSheet, right: AlertSheet) -> Bool {
        left === right
    }
}
