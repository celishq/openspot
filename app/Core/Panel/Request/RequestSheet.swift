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

    private static func firstOption(of field: TextBlock) -> String? {
        guard field.value(BlockKind.typeKey) == "choice" else { return nil }
        return SpotPart.options(of: field).first?.id
    }

    var spot: Spot {
        Spot(
            id: Self.id, name: request.title, url: URL(fileURLWithPath: NSTemporaryDirectory()), kind: .list, symbol: "", triggers: .sheet,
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
        guard request.buttons.contains(where: { $0.id == word }) else { return HostAnswer(frame: frame(holding: now)) }
        if let empty = request.fields.first(where: { $0.flag("required") == true && (now[PanelRequest.name(of: $0)] ?? "").allSatisfy(\.isWhitespace) }) {
            throw SpotError.failed(1, "Fill in \(empty.value("title") ?? PanelRequest.name(of: empty)) first.")
        }
        await end(request.id, request.answer(pressing: word, values: now))
        return HostAnswer(frame: "")
    }

    private func frame(holding values: [String: String]) -> String {
        let own = PanelRequest.ownPrefix
        let words = [
            request.sender.map { TextBlock("text", own + "sender", [("parent", own + "words"), ("class", "font-detail text-secondary"), ("value", $0)]) },
            TextBlock("text", own + "title", [("parent", own + "words"), ("class", "font-title"), ("value", request.title)]),
            request.detail.map { TextBlock("text", own + "detail", [("parent", own + "words"), ("class", "font-detail text-secondary"), ("value", $0)]) }
        ].compactMap { $0 }
        let fields = request.fields.flatMap { field -> [TextBlock] in
            let name = PanelRequest.name(of: field)
            let kept = field.dropping(["value"], children: []).fields
            return [TextBlock(fields: kept + (values[name].map { [.init(key: "value", value: $0)] } ?? []))] + field.children
        }
        let buttons = request.buttons.enumerated().map { place, button in
            TextBlock("button", button.id, [("parent", own + "buttons"), ("title", button.title)] + (place == request.buttons.count - 1 ? [("class", "bg-accent")] : []))
        }
        let blocks = [RootKey.block([.init(key: "class", value: "gap-section")]), TextBlock("box", own + "words", [("class", "gap-1 px-1.5 pt-1")])] + words + fields
            + [TextBlock("box", own + "buttons", [("class", "grid grid-cols-\(request.buttons.count) gap-inner")])] + buttons
        return blocks.map(\.text).joined(separator: "\n")
    }
}

extension RequestSheet: Equatable {
    public static func == (left: RequestSheet, right: RequestSheet) -> Bool {
        left === right
    }
}
