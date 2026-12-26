import CoreGraphics

public struct RowDrag: Equatable, Sendable {
    public enum Line: Hashable, Sendable {
        case head(String)
        case row(String)
    }

    private struct Slot: Equatable, Sendable {
        let line: Line
        let middle: CGFloat
        let step: CGFloat
    }

    public let run: String
    public private(set) var lift: CGFloat = 0
    private let slots: [Slot]
    private let from: Int
    private let first: Int
    private var to: Int

    init?(run: String, rows: RowGroup) {
        var slots: [Slot] = []
        var top: CGFloat = 0
        func add(_ line: Line, _ height: CGFloat) {
            slots.append(Slot(line: line, middle: top + height / 2, step: height + SpotTokens.listRowGap))
            top += height + SpotTokens.listRowGap
        }
        for item in rows.items {
            if rows.sections[item.run] != nil { add(.head(item.run), SpotTokens.listSection) }
            add(.row(item.run), SpotTokens.listRow)
        }
        guard let from = slots.firstIndex(where: { $0.line == .row(run) }) else { return nil }
        self.run = run
        self.slots = slots
        self.from = from
        to = from
        let start = rows.items.first?.isNewRow == true ? 1 : 0
        if slots.indices.contains(start), case .head = slots[start].line { first = start + 1 } else { first = start }
        guard from >= first else { return nil }
    }

    public func lifted(by lift: CGFloat) -> RowDrag {
        var next = self
        next.lift = min(max(lift, travel(to: first)), travel(to: slots.count - 1))
        let middle = slots[from].middle + next.lift
        let half = slots[from].step / 2
        let down = slots[(from + 1)...].prefix { middle > $0.middle - half }.count
        let up = slots[first..<from].reversed().prefix { middle < $0.middle + half }.count
        next.to = from + down - up
        return next
    }

    public func stepped(by step: Int) -> RowDrag? {
        let place = from + step
        guard place >= first, place < slots.count else { return nil }
        var next = self
        next.to = place
        next.lift = travel(to: place)
        return next
    }

    public var place: Int {
        to
    }

    public var top: CGFloat {
        slots[from].middle - SpotTokens.listRow / 2
    }

    public var rest: CGFloat {
        travel(to: to)
    }

    public var move: RowMove? {
        guard to != from else { return nil }
        let above = slot(to < from ? to - 1 : to)
        let below = slot(to < from ? to : to + 1)
        if case .row(let next)? = below?.line { return RowMove(item: run, place: .before(next)) }
        if case .row(let last)? = above?.line { return RowMove(item: run, place: .after(last)) }
        return nil
    }

    public func offset(of line: Line) -> CGFloat {
        guard to != from, line != .row(run), let index = slots.firstIndex(where: { $0.line == line }) else { return 0 }
        if index > from, index <= to { return -slots[from].step }
        if index >= to, index < from { return slots[from].step }
        return 0
    }

    private func slot(_ index: Int) -> Slot? {
        slots.indices.contains(index) ? slots[index] : nil
    }

    private func travel(to place: Int) -> CGFloat {
        place < from ? -slots[place..<from].reduce(0) { $0 + $1.step } : slots[(from + 1)..<(max(place, from) + 1)].reduce(0) { $0 + $1.step }
    }
}
