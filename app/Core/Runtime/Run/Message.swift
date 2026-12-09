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

    public var text: String? {
        let settings = settings.map { TextBlock.Field(key: "setting.\($0.key)", value: $0.value) }
        let keys = inputs.map { TextBlock.Field(key: "input.\($0.key)", value: $0.value) }
        let text = TextBlock(fields: keys).text + (given ?? "") + TextBlock(fields: settings).text
        return text.isEmpty && given == nil ? nil : text
    }

    public func block(id: Int, token: String) -> String {
        lines(after: [TextBlock.Field(key: "call", value: String(id)), TextBlock.Field(key: "token", value: token), TextBlock.Field(key: "arg", value: handler)])
    }

    func eventBlock() -> String {
        lines(after: [TextBlock.Field(key: "event", value: handler)])
    }

    private func lines(after head: [TextBlock.Field]) -> String {
        let fields = text.map { TextBlock.blocks(in: $0).flatMap(\.fields) } ?? []
        return TextBlock(fields: head + fields).text + "\n"
    }
}
