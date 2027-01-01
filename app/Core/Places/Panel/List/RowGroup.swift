import CoreGraphics

public struct RowGroup: Equatable, Sendable {
    public enum Place: Sendable {
        case top, scrolling, bottom
    }

    public let place: Place
    public let items: ArraySlice<SpotItem>
    public let sections: [String: String]
    private let edges: Edges

    init(_ place: Place, items: ArraySlice<SpotItem>, sections: [String: String] = [:], edges: Edges = Edges()) {
        self.place = place
        self.items = items
        self.sections = sections
        self.edges = edges
    }

    struct Edges: Equatable, Sendable {
        var firsts: Set<String> = []
        var lasts: Set<String> = []
        var headings = 0

        init() {}

        init(of items: ArraySlice<SpotItem>, bySection: Bool) {
            for (above, below) in zip(items, items.dropFirst()) where above.isHeading || below.isHeading || (bySection && above.section != below.section) {
                lasts.insert(above.run)
                firsts.insert(below.run)
            }
            headings = items.count(where: \.isHeading)
        }
    }

    public var isEmpty: Bool {
        items.isEmpty
    }

    public func ends(of run: String) -> (isFirst: Bool, isLast: Bool) {
        (items.first?.run == run || edges.firsts.contains(run), items.last?.run == run || edges.lasts.contains(run))
    }

    public func item(at y: CGFloat, in look: ListLook = .plain) -> SpotItem? {
        let step = look.step
        guard y >= 0 else { return nil }
        if sections.isEmpty, edges.headings == 0, look.table?.tall.isEmpty != false {
            let line = Int(y / step)
            guard y.truncatingRemainder(dividingBy: step) < step - look.gap, line < items.count else { return nil }
            let item = items[items.startIndex + line]
            return item.isSelectable ? item : nil
        }
        var top: CGFloat = 0
        for item in items {
            if sections[item.run] != nil { top += SpotTokens.listSection + look.gap }
            if y < top { return nil }
            let row = look.row(of: item)
            if y < top + row { return item.isSelectable ? item : nil }
            top += row + look.gap
        }
        return nil
    }
}
