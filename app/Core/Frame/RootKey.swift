public enum RootKey: String, CaseIterable, Sendable {
    case frame, title, detail, active, recents, hotkeys, shown, progress, value, type, wait, send
    case end, call, error
    case classes = "class"

    static let form = "form"
    static let out = "out"
    static let answers: Set<String> = [frame.rawValue, form, out, error.rawValue]

    private static let names = Set(allCases.map(\.rawValue))
    static let marks: Set<String> = [end.rawValue, call.rawValue]
    static let appKeys: Set<String> = [shown.rawValue]

    static func isKey(_ key: String, isApp: Bool) -> Bool {
        names.contains(key) && (isApp || !appKeys.contains(key)) || key == form
    }

    static func block(_ fields: [TextBlock.Field]) -> TextBlock {
        TextBlock(fields: [.init(key: frame.rawValue, value: "")] + fields)
    }

    static func starts(_ block: TextBlock) -> Bool {
        guard let key = block.fields.first?.key else { return false }
        return answers.contains(key)
    }

    static func isMark(_ block: TextBlock) -> Bool {
        block.fields.first.map { marks.contains($0.key) } ?? false
    }
}
