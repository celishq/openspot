import Foundation

public struct ValueType: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case text, number, bool, date, duration, url, file, secret, choice, attachment, pipe, item, channel
    }

    static let items = ValueType(.item, isList: true)
    static let channels = ValueType(.channel, isList: true)
    public static let names = Kind.allCases.filter { ![.item, .channel].contains($0) }.map(\.rawValue).joined(separator: ", ")
    static let settingNames = (Kind.allCases.filter { ![.attachment, .pipe, .item, .channel].contains($0) }.map(\.rawValue) + [items.name, channels.name]).joined(separator: ", ")

    static let ofInputs = Kind.allCases.filter { ![.item, .channel].contains($0) }.flatMap { $0 == .pipe ? [ValueType($0)] : [ValueType($0), ValueType($0, isList: true)] }
    static let ofSettings = Kind.allCases.filter { ![.attachment, .pipe].contains($0) }.flatMap { [.item, .channel].contains($0) ? [ValueType($0, isList: true)] : [ValueType($0), ValueType($0, isList: true)] }

    public let kind: Kind
    public let isList: Bool

    public init(_ kind: Kind, isList: Bool = false) {
        self.kind = kind
        self.isList = isList
    }

    public init?(name: String) {
        let isList = name.hasPrefix("[") && name.hasSuffix("]") && name.count > 2
        guard let kind = Kind(rawValue: isList ? String(name.dropFirst().dropLast()) : name) else { return nil }
        self.init(kind, isList: isList)
    }

    public var name: String {
        isList ? "[\(kind.rawValue)]" : kind.rawValue
    }

    public func accepts(_ value: String, options: [String] = []) -> Bool {
        switch kind {
        case .text, .secret, .attachment: true
        case .number: Double(value)?.isFinite == true
        case .bool: value == "true" || value == "false"
        case .date: Self.date(value) != nil
        case .duration: Double(value).map { $0.isFinite && $0 >= 0 } == true
        case .url: URL(string: value)?.scheme?.isEmpty == false
        case .file: value.hasPrefix("/")
        case .choice: options.contains(value)
        case .channel: Channel.isAddress(value)
        case .pipe, .item: false
        }
    }

    public var article: String {
        switch kind {
        case .text: "a text"
        case .number: "a number"
        case .bool: "true or false"
        case .date: "a date, such as 2026-11-22 or 2026-11-22T09:00:00Z"
        case .duration: "a number of seconds"
        case .url: "a URL, such as https://example.com"
        case .file: "a path that starts with /"
        case .secret: "a secret"
        case .choice: "one of its options"
        case .attachment: "a link, a text or files"
        case .pipe: "a stream of bytes"
        case .item: "an item that the spot prints"
        case .channel: "the address of a channel"
        }
    }

    func schema(options: [String]) -> [String: Any] {
        switch kind {
        case .text, .secret, .attachment, .item, .channel: ["type": "string"]
        case .number: ["type": "number"]
        case .bool: ["type": "boolean"]
        case .date: ["type": "string", "pattern": "^[0-9]{4}-[0-9]{2}-[0-9]{2}"]
        case .duration: ["type": "number", "minimum": 0]
        case .url: ["type": "string", "format": "uri"]
        case .file: ["type": "string", "pattern": "^/"]
        case .choice: ["enum": options]
        case .pipe: ["format": "pipe"]
        }
    }

    func script(options: [String]) -> String {
        let one = switch kind {
        case .number, .duration: "number"
        case .bool: "boolean"
        case .choice: options.map(SpotTypes.quoted).joined(separator: " | ")
        case .pipe: "Uint8Array"
        default: "string"
        }
        guard isList else { return one }
        return kind == .choice ? "(\(one))[]" : "\(one)[]"
    }

    func script(_ text: String) -> Any {
        switch kind {
        case .number, .duration: Double(text) ?? text
        case .bool: text == "true"
        default: text
        }
    }

    private static func date(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withFullDate]
        return formatter.date(from: text)
    }
}
