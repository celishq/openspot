import Foundation

public struct KeptAction: Hashable, Sendable {
    static let table = "actions"
    static let limit = 100

    public let spot: String
    public let id: String
    public var title: String?
    public var icon: String?
    public var value: String?
    public var isRemoved = false

    public init(spot: String, id: String, title: String? = nil, icon: String? = nil, value: String? = nil, isRemoved: Bool = false) {
        self.spot = spot
        self.id = id
        self.title = title
        self.icon = icon
        self.value = value
        self.isRemoved = isRemoved
    }

    init?(_ table: ConfigDocument.Table) {
        guard case .string(let spot)? = table["spot"], case .string(let id)? = table["id"], Manifest.Setting.isKey(id) else { return nil }
        self.init(spot: spot, id: id, isRemoved: table["removed"] == .boolean(true))
        if case .string(let text)? = table["title"], !text.isEmpty { title = text }
        if case .string(let text)? = table["icon"] { icon = text }
        if case .string(let text)? = table["value"] { value = text }
    }

    var table: ConfigDocument.Table {
        ConfigDocument.Table(Self.table, [
            ("spot", .string(spot)), ("id", .string(id)), ("title", title.map { .string($0) }), ("icon", icon.map { .string($0) }), ("value", value.map { .string($0) }), ("removed", isRemoved ? .boolean(true) : nil)
        ])
    }
}
