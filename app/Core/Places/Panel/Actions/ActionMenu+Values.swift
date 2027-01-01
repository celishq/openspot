import Foundation

extension ActionMenu.Row {
    private static let more = "…"

    public var mark: String {
        keyLabel.isEmpty ? code ?? "" : keyLabel
    }

    func isCode(_ text: String) -> Bool {
        code?.lowercased() == text.lowercased()
    }

    var name: String {
        title.hasSuffix(Self.more) ? String(title.dropLast(Self.more.count)) : title
    }

    func given(number text: String) -> [ActionMenu.Row] {
        let typed = TypedNumber(text.trimmingCharacters(in: .whitespaces)).filter { $0.words.isEmpty && !$0.isOfCode }
        return typed.flatMap(given).map { [$0] } ?? []
    }

    func given(_ typed: TypedNumber) -> ActionMenu.Row? {
        guard let asks, let action, asks.pattern?.matches(typed.value) != false, typed.isOfCode ? isCode(typed.words) : isNamed(typed.words) else { return nil }
        var row = titled("\(name) \(typed.value)")
        row.asks = nil
        row.needsOnlyNumber = false
        row.action = action.giving(typed.value, as: asks.name)
        row.code = code.map { "\($0)=\(typed.value)" }
        row.keyLabel = ""
        return row
    }

    private func isNamed(_ words: String) -> Bool {
        let names = Self.words(of: title) + [code?.lowercased()].compactMap(\.self)
        return Self.words(of: words).allSatisfy { word in names.contains { $0.hasPrefix(word) } }
    }

    private static func words(of text: String) -> [String] {
        text.lowercased().split { $0.isWhitespace || Self.more.contains($0) }.map(String.init)
    }
}

extension ActionMenu {
    public var prompt: String {
        asking?.name ?? "Search actions"
    }

    var miss: String? {
        guard let asking else { return query.isEmpty ? nil : "No action matches “\(query)”" }
        let typed = query.trimmingCharacters(in: .whitespaces)
        return typed.isEmpty ? "Type a number" : "\(asking.name) doesn't take “\(typed)”"
    }

    private static func several(_ text: String, in rows: [Row]) -> [Row] {
        let typed = text.split(whereSeparator: \.isWhitespace).map(String.init)
        let found = typed.compactMap { piece in
            TypedNumber(piece).filter(\.isOfCode).map { typed in rows.lazy.compactMap { $0.given(typed) }.first } ?? rows.first { $0.isCode(piece) && $0.asks == nil }
        }
        let codes = Set(typed.map { $0.prefix { $0 != "=" }.lowercased() })
        let actions = found.compactMap(\.action)
        guard typed.count > 1, actions.count == typed.count, codes.count == typed.count else { return [] }
        return [Row(title: found.map(\.title).joined(separator: ", "), keyLabel: "", action: actions[0].then(Array(actions.dropFirst())))]
    }

    static func found(_ text: String, in rows: [Row], named: [Row]) -> [Row] {
        let text = text.trimmingCharacters(in: .whitespaces)
        let given = TypedNumber(text).map { typed in rows.compactMap { $0.given(typed) } } ?? []
        return several(text, in: rows) + given + named.filter { $0.isCode(text) } + named.filter { !$0.isCode(text) }
    }
}
