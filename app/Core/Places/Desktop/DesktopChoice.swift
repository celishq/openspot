public struct DesktopChoice: Equatable, Sendable {
    static let keys: Set<String> = ["on", "place", "size", "front"]

    public var isOn: Bool?
    public var place: DesktopPlace?
    public var size: SpotSize?
    public var isInFront = false

    public init() {}

    init?(_ value: ConfigDocument.Value) {
        guard case .table(let table) = value, Set(table.keys).isSubset(of: Self.keys) else { return nil }
        for (key, value) in table {
            switch (key, value) {
            case ("on", .boolean(let isOn)): self.isOn = isOn
            case ("front", .boolean(let isInFront)): self.isInFront = isInFront
            case ("place", .string(let text)):
                guard let place = DesktopPlace(text: text) else { return nil }
                self.place = place
            case ("size", .string(let name)):
                guard let size = SpotSize(name: name) else { return nil }
                self.size = size
            default: return nil
            }
        }
    }

    static func split(_ value: ConfigDocument.Value) -> (read: DesktopChoice, rest: ConfigDocument.Value?) {
        guard case .table(let table) = value else { return (DesktopChoice(), value) }
        let read = table.filter { DesktopChoice(.table([$0.key: $0.value])) != nil }
        let rest = table.filter { read[$0.key] == nil }
        return (DesktopChoice(.table(read)) ?? DesktopChoice(), rest.isEmpty ? nil : .table(rest))
    }

    var value: ConfigDocument.Value? {
        var table: [String: ConfigDocument.Value] = [:]
        table["on"] = isOn.map { .boolean($0) }
        table["place"] = (place?.text).map { .string($0) }
        table["size"] = (size?.name).map { .string($0) }
        if isInFront { table["front"] = .boolean(true) }
        return table.isEmpty ? nil : .table(table)
    }
}
