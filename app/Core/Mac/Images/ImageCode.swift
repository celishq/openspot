import Foundation

public struct ImageCode: Equatable, Sendable {
    public let code: String
    public let kind: String

    public init(code: String, kind: String) {
        self.code = code
        self.kind = kind
    }

    var block: TextBlock {
        TextBlock(fields: [.init(key: "code", value: code), .init(key: "kind", value: kind)])
    }
}
