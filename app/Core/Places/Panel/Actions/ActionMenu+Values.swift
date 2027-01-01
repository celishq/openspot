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
        let text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return number?.isRequired == false ? [free] : [] }
        let typed = TypedNumber(text).filter { $0.words.isEmpty && !$0.isOfCode }
        return typed.flatMap(given).map { [$0] } ?? []
    }

    func given(_ typed: TypedNumber) -> ActionMenu.Row? {
        guard let number, let action, number.pattern?.matches(typed.value) != false, typed.isOfCode ? isCode(typed.words) : isNamed(typed.words) else { return nil }
        var row = titled("\(name) \(typed.value)")
        row.number = nil
        row.action = action.giving(typed.value, as: number.name)
        row.code = code.map { "\($0)=\(typed.value)" }
        row.keyLabel = ""
        return row
    }

    private var free: ActionMenu.Row {
        var row = self
        row.number = nil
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
    public var query: String {
        field.text
    }

    public var prompt: String {
        field.prompt
    }

    public var takesNumber: Bool {
        field.isNumber
    }

    private static func several(_ text: String, in rows: [Row]) -> [Row] {
        let typed = text.split(whereSeparator: \.isWhitespace).map(String.init)
        let found = typed.compactMap { piece in
            TypedNumber(piece).filter(\.isOfCode).map { typed in rows.lazy.compactMap { $0.given(typed) }.first } ?? rows.first { $0.isCode(piece) && $0.number == nil }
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
