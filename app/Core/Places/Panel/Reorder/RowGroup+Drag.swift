import CoreGraphics

extension RowGroup {
    public enum Line: Hashable, Sendable {
        case head(String)
        case row(String)
    }

    func drag(of run: String) -> RowDrag<Line>? {
        var lines: [Line] = []
        var steps: [CGFloat] = []
        for item in items {
            if sections[item.run] != nil {
                lines.append(.head(item.run))
                steps.append(SpotTokens.listSection + SpotTokens.listRowGap)
            }
            lines.append(.row(item.run))
            steps.append(SpotTokens.listRow + SpotTokens.listRowGap)
        }
        var first = items.first?.isNewRow == true ? 1 : 0
        if lines.indices.contains(first), case .head = lines[first] { first += 1 }
        guard first < lines.count else { return nil }
        return RowDrag(.row(run), in: lines, steps: steps, movable: first..<lines.count)
    }
}

extension RowDrag where Line == RowGroup.Line {
    public var move: RowMove? {
        guard place != from, case .row(let run) = held else { return nil }
        let below = place < from ? place : place + 1
        if lines.indices.contains(below), case .row(let next) = lines[below] { return RowMove(item: run, place: .before(next)) }
        let above = place < from ? place - 1 : place
        if lines.indices.contains(above), case .row(let last) = lines[above] { return RowMove(item: run, place: .after(last)) }
        return nil
    }
}
