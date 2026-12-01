import Foundation

public struct CallStatus: Equatable, Sendable {
    public let title: String?
    public let detail: String?
    public let icon: Icon?
    public let fill: Double?

    public init(title: String? = nil, detail: String? = nil, icon: Icon? = nil, fill: Double? = nil) {
        self.title = title
        self.detail = detail
        self.icon = icon
        self.fill = fill
    }

    init(_ block: TextBlock) {
        self.init(
            title: block.value("title"),
            detail: block.value("detail"),
            icon: block.value("icon").flatMap(Icon.init(text:)),
            fill: block.number("progress").map { min(max($0, 0), 1) }
        )
    }
}
