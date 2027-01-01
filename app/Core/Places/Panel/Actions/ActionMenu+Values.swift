import Foundation

extension ActionMenu.Row {
    private static let more = "…"

    public var mark: String {
        keyLabel.isEmpty ? code ?? "" : keyLabel
    }

    func isCode(_ text: String) -> Bool {
        code?.lowercased() == text.lowercased()
    }

    func given(_ typed: TypedNumber) -> ActionMenu.Row? {
        guard let asks, let action, asks.pattern?.matches(typed.value) != false, typed.isOfCode ? isCode(typed.words) : isNamed(typed.words) else { return nil }
        let name = title.hasSuffix(Self.more) ? String(title.dropLast(Self.more.count)) : title
        var row = titled("\(name) \(typed.value)")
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
    static func found(_ text: String, in rows: [Row], named: [Row]) -> [Row] {
        let text = text.trimmingCharacters(in: .whitespaces)
        let given = TypedNumber(text).map { typed in rows.compactMap { $0.given(typed) } } ?? []
        return given + named.filter { $0.isCode(text) } + named.filter { !$0.isCode(text) }
    }
}
