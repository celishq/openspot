import CoreGraphics

public struct RowGroup: Equatable, Sendable {
    public enum Place: Sendable {
        case top, scrolling, bottom
    }

    public let place: Place
    public let items: ArraySlice<SpotItem>
    public let sections: [String: String]

    init(_ place: Place, items: ArraySlice<SpotItem>, sections: [String: String] = [:]) {
        self.place = place
        self.items = items
        self.sections = sections
    }

    public var isEmpty: Bool {
        items.isEmpty
    }

    public func item(at y: CGFloat) -> SpotItem? {
        let step = SpotTokens.listRow + SpotTokens.listRowGap
        guard y >= 0 else { return nil }
        if sections.isEmpty {
            let line = Int(y / step)
            guard y.truncatingRemainder(dividingBy: step) < SpotTokens.listRow, line < items.count else { return nil }
            let item = items[items.startIndex + line]
            return item.isSelectable ? item : nil
        }
        var top: CGFloat = 0
        for item in items {
            if sections[item.run] != nil { top += SpotTokens.listSection + SpotTokens.listRowGap }
            if y < top { return nil }
            if y < top + SpotTokens.listRow { return item.isSelectable ? item : nil }
            top += step
        }
        return nil
    }
}
