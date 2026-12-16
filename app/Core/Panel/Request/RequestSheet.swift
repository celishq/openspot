import Foundation
import Synchronization

public final class RequestSheet: Sendable {
    public static let id = "openspot/request"
    private static let inputPrefix = "input."

    let request: PanelRequest
    private let values: Mutex<[String: String]>
    private let end: @Sendable (PanelRequest.ID, String) async -> Void

    init(_ request: PanelRequest, end: @escaping @Sendable (PanelRequest.ID, String) async -> Void) {
        self.request = request
        self.end = end
        let chosen = request.fields.compactMap { field in
            (field.value("value") ?? Self.firstOption(of: field)).map { (PanelRequest.name(of: field), $0) }
        }
        values = Mutex(Dictionary(chosen, uniquingKeysWith: { first, _ in first }))
    }

    private static func isList(_ field: TextBlock) -> Bool {
        field.value(BlockKind.typeKey) == "[choice]" || field.value(BlockKind.variantKey) == "list"
    }

    private static func isLabelled(_ field: TextBlock) -> Bool {
        isList(field) || (field.value(BlockKind.typeKey) ?? "text") == "text"
    }

    private static func height(of field: TextBlock) -> String? {
        guard isList(field) else { return nil }
        let rows = CGFloat(field.children.count)
        let needed = (rows * SpotTokens.listRow + (rows - 1) * SpotTokens.listRowGap) / 4
        let steps = [12, 14, 16] + stride(from: 20, through: 64, by: 4) + [72, 80, 96]
        return "h-\(steps.first { CGFloat($0) >= needed } ?? 96)"
    }

    private static func firstOption(of field: TextBlock) -> String? {
        guard field.value(BlockKind.typeKey) == "choice" else { return nil }
        return SpotPart.options(of: field).first?.id
    }

    var spot: Spot {
        Spot(
            id: Self.id, name: request.sender ?? PanelRequest.noSender, url: URL(fileURLWithPath: NSTemporaryDirectory()), kind: .list, symbol: "", triggers: .sheet,
            isFound: false, order: .max, host: .request(self), isOnPanel: false
        ).builtIn()
    }

    func answer(_ arguments: [String], input: String?) async throws -> HostAnswer {
        let names = Set(request.fields.map(PanelRequest.name))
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
        guard request.buttons.contains(where: { $0.id == word }) else { return HostAnswer(frame: frame) }
        if let empty = request.fields.first(where: { $0.flag("required") == true && (now[PanelRequest.name(of: $0)] ?? "").allSatisfy(\.isWhitespace) }) {
            throw SpotError.failed(1, "Fill in \(empty.value("title") ?? PanelRequest.name(of: empty)) first.")
        }
        await end(request.id, request.answer(pressing: word, values: now))
        return HostAnswer(frame: "")
    }

    var frame: String {
        let values = values.withLock { $0 }
        let own = PanelRequest.ownPrefix
        let words = [
            TextBlock("text", own + "title", [("parent", own + "words"), ("class", "font-title"), ("value", request.title)]),
            request.detail.map { TextBlock("text", own + "detail", [("parent", own + "words"), ("class", "font-detail text-secondary"), ("value", $0)]) }
        ].compactMap { $0 }
        let fields = request.fields.flatMap { field -> [TextBlock] in
            let name = PanelRequest.name(of: field)
            let added = [values[name].map { TextBlock.Field(key: "value", value: $0) }, Self.height(of: field).map { .init(key: ViewNode.classKey, value: $0) }].compactMap { $0 }
            let kept = field.dropping(["value"], children: []).fields + added
            guard Self.isLabelled(field), let title = field.value("title") else { return [TextBlock(fields: kept)] + field.children }
            let box = own + "field." + name
            return [
                TextBlock("box", box, [("class", "gap-1")]),
                TextBlock("text", own + "label." + name, [("parent", box), ("class", "font-detail text-secondary"), ("value", title)]),
                TextBlock(fields: kept + [.init(key: ViewNode.parentKey, value: box)])
            ] + field.children
        }
        let buttons = request.buttons.enumerated().map { place, button in
            TextBlock("button", button.id, [("parent", own + "buttons"), ("title", button.title)] + (place == request.buttons.count - 1 ? [("class", "bg-accent")] : []))
        }
        let blocks = [RootKey.block([.init(key: "class", value: "gap-section")]), TextBlock("box", own + "words", [("class", "gap-1 pt-1")])] + words + fields
            + [TextBlock("box", own + "buttons", [("class", "grid grid-cols-\(request.buttons.count) gap-inner")])] + buttons
        return blocks.map(\.text).joined(separator: "\n")
    }
}

extension RequestSheet: Equatable {
    public static func == (left: RequestSheet, right: RequestSheet) -> Bool {
        left === right
    }
}
