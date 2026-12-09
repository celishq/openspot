import Foundation

public struct TextBlock: Equatable, Sendable {
    public struct Field: Equatable, Sendable {
        public let key: String
        public let value: String

        public init(key: String, value: String) {
            self.key = key
            self.value = value
        }
    }

    public let fields: [Field]
    public let firstLine: String
    public let children: [TextBlock]

    public init(fields: [Field], firstLine: String = "", children: [TextBlock] = []) {
        self.fields = fields
        self.firstLine = firstLine
        self.children = children
    }

    init(_ kind: String, _ id: String, _ fields: [(String, String)]) {
        self.init(fields: [Field(key: kind, value: id)] + fields.map { Field(key: $0.0, value: $0.1) }, firstLine: "\(kind)=\(id)")
    }

    func adding(child: TextBlock) -> TextBlock {
        TextBlock(fields: fields, firstLine: firstLine, children: children + [child])
    }

    func dropping(_ keys: [String], children kept: [TextBlock]) -> TextBlock {
        guard !keys.isEmpty || kept != children else { return self }
        let fields = fields.enumerated().filter { $0.offset == 0 || !keys.contains($0.element.key) }.map(\.element)
        return TextBlock(fields: fields, firstLine: firstLine, children: kept)
    }

    func replacing(child: TextBlock) -> TextBlock {
        let id = child.fields.first?.value
        return TextBlock(fields: fields, firstLine: firstLine, children: children.map { $0.fields.first?.value == id ? $0.patched(by: child) : $0 })
    }

    public static func blocks(in output: String) -> [TextBlock] {
        SpotLines(output, isFrame: false).blocks
    }

    public var text: String {
        fields.map { "\($0.key)=\(SpotLines.escaped($0.value))\n" }.joined()
    }

    public func value(_ key: String) -> String? {
        fields.first { $0.key == key && !$0.value.isEmpty }?.value
    }

    public func values(_ key: String) -> [String] {
        fields.filter { $0.key == key && !$0.value.isEmpty }.map(\.value)
    }

    public func number(_ key: String) -> Double? {
        value(key).flatMap(Double.init).flatMap { $0.isFinite ? $0 : nil }
    }

    public func flag(_ key: String) -> Bool? {
        value(key).flatMap(Bool.init)
    }

    public func value<Key: RawRepresentable>(_ key: Key) -> String? where Key.RawValue == String {
        value(key.rawValue)
    }

    public func values<Key: RawRepresentable>(_ key: Key) -> [String] where Key.RawValue == String {
        values(key.rawValue)
    }

    public func number<Key: RawRepresentable>(_ key: Key) -> Double? where Key.RawValue == String {
        number(key.rawValue)
    }

    public func flag<Key: RawRepresentable>(_ key: Key) -> Bool? where Key.RawValue == String {
        flag(key.rawValue)
    }
}
