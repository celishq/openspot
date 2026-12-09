import Foundation

public struct Message: Equatable, Sendable {
    public var handler: String
    public var inputs: [TextBlock.Field]
    public var given: String?
    public var settings: [TextBlock.Field]

    public init(_ handler: String, inputs: [TextBlock.Field] = [], given: String? = nil, settings: [TextBlock.Field] = []) {
        self.handler = handler
        self.inputs = inputs
        self.given = given
        self.settings = settings
    }

    static let dryRun = TextBlock.Field(key: "openspot.dry-run", value: "true")

    public static func stopBlock(id: Int) -> String {
        TextBlock(fields: [TextBlock.Field(key: "stop", value: String(id))]).text + "\n"
    }

    public var text: String? {
        let settings = settings.map { TextBlock.Field(key: "setting.\($0.key)", value: $0.value) }
        let keys = inputs.map { TextBlock.Field(key: "input.\($0.key)", value: $0.value) }
        let text = TextBlock(fields: keys).text + (given ?? "") + TextBlock(fields: settings).text
        return text.isEmpty && given == nil ? nil : text
    }

    public func block(id: Int, token: String? = nil) -> String {
        let call = [TextBlock.Field(key: "call", value: String(id))] + (token.map { [TextBlock.Field(key: "token", value: $0)] } ?? []) + [TextBlock.Field(key: "arg", value: handler)]
        let lines = (text ?? "").utf8.split(separator: UInt8(ascii: "\n")).map { String(decoding: $0, as: UTF8.self) }.filter { !$0.allSatisfy(\.isWhitespace) }
        return TextBlock(fields: call).text + lines.map { $0 + "\n" }.joined() + "\n"
    }
}
