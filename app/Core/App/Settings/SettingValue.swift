import Foundation

public enum SettingValue: Equatable, Sendable {
    case unset
    case flag(Bool)
    case shortcut([String])
    case text(String)
    case secret
    case paths([String])
    case values([String])
    case unread

    init(_ text: String, of kind: SettingRow.Kind) {
        guard !text.isEmpty else {
            self = .unset
            return
        }
        self = switch kind {
        case .toggle: .flag(text == "true")
        case .key: .shortcut(Shortcut.caps(text))
        case .secret: .secret
        case .field, .text, .choice, .form, .file, .sound: .text(text)
        case .files: .paths(text.split(separator: "\n").map(String.init))
        case .list, .items, .channels: .values(text.split(separator: "\n").map(String.init))
        }
    }

    public var word: String {
        switch self {
        case .unset: "Not set"
        case .flag(let isOn): isOn ? "On" : "Off"
        case .shortcut(let caps): caps.joined()
        case .text(let text): text
        case .secret: "Set"
        case .paths(let paths): paths.map { ($0 as NSString).lastPathComponent }.joined(separator: ", ")
        case .values(let values): values.joined(separator: ", ")
        case .unread: "Checking"
        }
    }

    public var isOn: Bool {
        self == .flag(true)
    }

    public var caps: [String] {
        guard case .shortcut(let caps) = self else { return [] }
        return caps
    }

    public var items: [String] {
        switch self {
        case .paths(let items), .values(let items): items
        default: []
        }
    }

    public var text: String {
        guard case .text(let text) = self else { return "" }
        return text
    }
}
