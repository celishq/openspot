import Foundation

public struct CalendarList: Equatable, Sendable {
    public enum Kind: Sendable {
        case subscription, birthday, readOnly
    }

    public let id: String
    public let title: String
    public let account: String
    public let color: String?
    public let kind: Kind?
    public let isUnticked: Bool

    public init(id: String, title: String, account: String, color: String?, kind: Kind? = nil, isUnticked: Bool = false) {
        self.id = id
        self.title = title
        self.account = account
        self.color = color
        self.kind = kind
        self.isUnticked = isUnticked
    }

    static func hidden(_ lists: [CalendarList]) -> [String] {
        let unticked = lists.filter(\.isUnticked)
        return (unticked.isEmpty ? lists.filter { $0.kind != nil } : unticked).map(\.id)
    }

    func row(isHidden: Bool = false) -> TextBlock {
        TextBlock(fields: [.init(key: "item", value: id), .init(key: "title", value: title), .init(key: "detail", value: account)]
            + (color.map { [.init(key: "color", value: $0)] } ?? [])
            + (isHidden ? [.init(key: "hidden", value: "true")] : []))
    }
}
