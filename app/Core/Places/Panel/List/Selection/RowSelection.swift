public struct RowSelection: Equatable, Sendable {
    static let key = "select"
    static let many = "many"

    public private(set) var items: [SpotItem] = []

    static func takes(_ item: SpotItem) -> Bool {
        item.isSelectable && item.pin == nil && !item.isNewRow && !item.isHeading
    }

    static func faults(in list: TextBlock) -> [String] {
        guard let text = list.value(key) else { return [] }
        let name = list.fields.first?.value ?? ""
        guard text == many else { return ["the list \(name) has select=\(text), which is no kind of selection. Use select=\(many)"] }
let isGrid = Style(classes: list.value(ViewNode.classKey) ?? "").resolved(for: [.sheet]).arrangement == .grid
        return isGrid ? ["the list \(name) is a grid, whose items can't be selected. Remove select=\(many), or its grid classes"] : []
    }

    public func holds(_ run: String) -> Bool {
        items.contains { $0.run == run }
    }

    mutating func turn(_ item: SpotItem) {
        if holds(item.run) { items.removeAll { $0.run == item.run } } else { items.append(item) }
    }

    mutating func add(_ more: some Sequence<SpotItem>) {
        let held = Set(items.map(\.run))
        items += more.filter { Self.takes($0) && !held.contains($0.run) }
    }

    mutating func meet(_ rows: [SpotItem], isAll: Bool) {
        guard !items.isEmpty else { return }
        let now = Dictionary(rows.lazy.filter(Self.takes).map { ($0.run, $0) }) { first, _ in first }
        items = items.compactMap { now[$0.run] ?? (isAll ? nil : $0) }
    }

    mutating func drop(_ runs: Set<String>) {
        items.removeAll { runs.contains($0.run) }
    }

    mutating func clear() {
        items = []
    }
}
