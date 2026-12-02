import Foundation

public struct CalendarList: Equatable, Sendable {
    public enum Kind: String, Sendable {
        case subscription, birthday
        case readOnly = "read-only"
    }

    public let id: String
    public let title: String
    public let account: String
    public let color: String?
    public let kind: Kind?
    public let isHidden: Bool

    public init(id: String, title: String, account: String, color: String?, kind: Kind? = nil, isHidden: Bool = false) {
        self.id = id
        self.title = title
        self.account = account
        self.color = color
        self.kind = kind
        self.isHidden = isHidden
    }

    var row: TextBlock {
        TextBlock(fields: [.init(key: "item", value: id), .init(key: "title", value: title), .init(key: "detail", value: account)]
            + (color.map { [.init(key: "color", value: $0)] } ?? [])
            + (kind.map { [.init(key: "type", value: $0.rawValue)] } ?? [])
            + (isHidden ? [.init(key: "hidden", value: "true")] : []))
    }
}
