import CoreGraphics

public struct RowGroup: Equatable, Sendable {
    public enum Place: Sendable {
        case top, scrolling, bottom
    }

    public let place: Place
    public let items: ArraySlice<SpotItem>
    public let sections: [String: String]
    private let sectionEnds: Set<String>

    init(_ place: Place, items: ArraySlice<SpotItem>, sections: [String: String] = [:], sectionEnds: Set<String> = []) {
        self.place = place
        self.items = items
        self.sections = sections
        self.sectionEnds = sectionEnds
    }

    public var isEmpty: Bool {
        items.isEmpty
    }

    public func ends(of run: String) -> (isFirst: Bool, isLast: Bool) {
        (items.first?.run == run || sections[run] != nil, items.last?.run == run || sectionEnds.contains(run))
    }

    public func item(at y: CGFloat, in look: ListLook = .plain) -> SpotItem? {
        let step = look.step
        guard y >= 0 else { return nil }
        if sections.isEmpty, look.table?.tall.isEmpty != false {
            let line = Int(y / step)
            guard y.truncatingRemainder(dividingBy: step) < step - look.gap, line < items.count else { return nil }
            let item = items[items.startIndex + line]
            return item.isSelectable ? item : nil
        }
        var top: CGFloat = 0
        for item in items {
            if sections[item.run] != nil { top += SpotTokens.listSection + look.gap }
            if y < top { return nil }
            let row = look.row(of: item.run)
            if y < top + row { return item.isSelectable ? item : nil }
            top += row + look.gap
        }
        return nil
    }
}
