import Foundation

public struct PanelLayout: Equatable, Sendable {
    public static let widths = [4, 6, 8]
    public static let mostRows = 28

    public let columns: Int
    public let rows: Int

    public init(columns: Int = SpotTokens.columns, rows: Int = PanelLayout.mostRows) {
        self.columns = columns
        self.rows = rows
    }

    public func place(_ spots: [PanelSpot], first: [Int] = []) -> [SpotPlacement] {
        var taken = Array(repeating: false, count: columns * rows)
        var placements: [SpotPlacement] = []
        let reading = { (cell: PanelCell) in cell.row * columns + cell.column }
        let cells = spots.map { $0.cell.flatMap { holds($0) ? $0 : nil } }
        let held = spots.indices.filter { !first.contains($0) && cells[$0] != nil }
            .sorted { (reading(cells[$0]!), $0) < (reading(cells[$1]!), $1) }
        let loose = spots.indices.filter { !first.contains($0) && cells[$0] == nil }
        for index in first + held + loose where spots.indices.contains(index) {
            let spot = spots[index]
            let start = first.contains(index) ? spot.cell.map { clamped($0, for: spot.size) } : cells[index]
            guard let cell = freeCell(for: spot.size, from: start.map(reading) ?? 0, in: taken) else { continue }
            mark(cell, spot.size, in: &taken)
            placements.append(SpotPlacement(index: index, row: cell.row, column: cell.column, size: spot.size))
        }
        return placements.sorted { $0.index < $1.index }
    }

    public func room(for guests: [PanelSpot], among placements: [SpotPlacement]) -> (others: [SpotPlacement], guests: [SpotPlacement]) {
        let count = placements.count
        let spots = placements.map { PanelSpot(size: $0.size, cell: $0.cell) } + guests
        let laid = place(spots, first: Array(count..<spots.count))
        return (laid.filter { $0.index < count }.map { $0.reindexed(placements[$0.index].index) }, laid.filter { $0.index >= count })
    }

    public func showing(_ placements: [SpotPlacement], rows shown: [Int: Int]) -> [SpotPlacement] {
        var next = placements
        var freed: Set<Int> = []
        for place in placements.indices.sorted(by: { (placements[$0].row, placements[$0].column) < (placements[$1].row, placements[$1].column) }) {
            let card = next[place]
            guard let rows = shown[card.index], rows != card.size.rows else { continue }
            let foot = card.row + card.size.rows
            let columns = card.column..<(card.column + card.size.columns)
            let under = next.filter { $0.index != card.index && columns.overlaps($0.column..<($0.column + $0.size.columns)) && $0.row >= foot }
            let shift = max(card.row + rows - (under.map(\.row).min() ?? .max), 0)
            next = next.map { $0.index != card.index && $0.row >= foot ? $0.moved(down: shift) : $0 }
            next[place] = SpotPlacement(index: card.index, row: card.row, column: card.column, size: SpotSize(columns: card.size.columns, rows: rows))
            freed = Set(freed.map { $0 >= foot ? $0 + shift : $0 })
            if rows < card.size.rows { freed.formUnion((card.row + rows)..<foot) }
        }
        next.removeAll { $0.size.rows == 0 }
        freed.subtract(next.flatMap { $0.row..<($0.row + $0.size.rows) })
        return next.map { card in card.moved(down: -freed.filter { $0 < card.row }.count) }
    }

    public func list(_ sizes: [SpotSize]) -> [SpotPlacement] {
        PanelLayout(columns: columns, rows: sizes.reduce(0) { $0 + $1.rows }).place(sizes.map { PanelSpot(size: $0, cell: nil) })
    }

    public func size(of size: SpotSize, at cell: PanelCell, among others: [SpotPlacement], choices: [SpotSize]) -> SpotSize {
        let taken = occupancy(of: others)
        if fits(size, at: cell, in: taken) { return size }
        guard fits(.small, at: cell, in: taken) else { return size }
        let area = { (size: SpotSize) in size.columns * size.rows }
        return choices
            .filter { area($0) <= area(size) && $0.columns <= size.columns && $0.rows <= size.rows }
            .sorted { (area($0), $0.columns) > (area($1), $1.columns) }
            .first { fits($0, at: cell, in: taken) } ?? size
    }

    public func fit(_ size: SpotSize, at cell: PanelCell, among others: [SpotPlacement], choices: [SpotSize]) -> SpotSize? {
        let fitted = self.size(of: size, at: cell, among: others, choices: choices)
        return fits(fitted, at: cell, in: occupancy(of: others)) ? fitted : nil
    }

    public func opened(around placements: [SpotPlacement], for size: SpotSize = .small) -> PanelLayout {
        let foot = placements.map { $0.row + $0.size.rows }.max() ?? 0
        return PanelLayout(columns: columns, rows: min(max(SpotTokens.rows, foot + size.rows), rows))
    }

    public func freeCells(around placements: [SpotPlacement]) -> [PanelCell] {
        let taken = occupancy(of: placements)
        return taken.indices.filter { !taken[$0] }.map { PanelCell(row: $0 / columns, column: $0 % columns) }
    }

    public func cell(near point: CGPoint, for size: SpotSize) -> PanelCell {
        let step = (x: SpotTokens.cell + SpotTokens.columnGap, y: SpotTokens.cell + SpotTokens.rowGap)
        return clamped(PanelCell(row: Int((point.y / step.y).rounded()), column: Int((point.x / step.x).rounded())), for: size)
    }

    public func neighbour(of index: Int, in placements: [SpotPlacement], dx: Int, dy: Int) -> Int? {
        guard let here = placements.at(index) else { return nil }
        let isVertical = dy != 0
        let ahead = placements.filter { spot in
            if isVertical {
                return dy > 0 ? spot.row >= here.row + here.size.rows : spot.row + spot.size.rows <= here.row
            }
            let inRow = spot.row < here.row + here.size.rows && here.row < spot.row + spot.size.rows
            return inRow && (dx > 0 ? spot.column >= here.column + here.size.columns : spot.column + spot.size.columns <= here.column)
        }
        func gap(_ spot: SpotPlacement) -> Int {
            if isVertical { return dy > 0 ? spot.row - here.row : here.row - spot.row - spot.size.rows }
            return dx > 0 ? spot.column - here.column : here.column - spot.column - spot.size.columns
        }
        func offset(_ spot: SpotPlacement) -> Int {
            isVertical
                ? abs(2 * spot.column + spot.size.columns - 2 * here.column - here.size.columns)
                : abs(2 * spot.row + spot.size.rows - 2 * here.row - here.size.rows)
        }
        guard let nearest = ahead.map(gap).min() else { return nil }
        return ahead
            .filter { gap($0) == nearest }
            .min { (offset($0), $0.index) < (offset($1), $1.index) }?
            .index
    }

    public func wrapped(of index: Int, in placements: [SpotPlacement], dx: Int, dy: Int) -> Int? {
        guard let here = placements.at(index) else { return nil }
        let isVertical = dy != 0
        let lane = placements.filter { spot in
            isVertical
                ? spot.column < here.column + here.size.columns && here.column < spot.column + spot.size.columns
                : spot.row < here.row + here.size.rows && here.row < spot.row + spot.size.rows
        }
        func start(_ spot: SpotPlacement) -> Int {
            if isVertical { return dy > 0 ? spot.row : -(spot.row + spot.size.rows) }
            return dx > 0 ? spot.column : -(spot.column + spot.size.columns)
        }
        func offset(_ spot: SpotPlacement) -> Int {
            isVertical ? abs(spot.column - here.column) : abs(spot.row - here.row)
        }
        let far = lane.min { (start($0), offset($0), $0.index) < (start($1), offset($1), $1.index) }?.index
        return far == index ? nil : far
    }

    public func first(in placements: [SpotPlacement]) -> Int? {
        placements.min { ($0.row, $0.column) < ($1.row, $1.column) }?.index
    }

    public func moved(_ index: Int, to cell: PanelCell, size: SpotSize, in placements: [SpotPlacement]) -> [SpotPlacement]? {
        var spots = placements.map { PanelSpot(size: $0.size, cell: $0.cell) }
        guard let moving = placements.firstIndex(where: { $0.index == index }) else { return nil }
        spots[moving] = PanelSpot(size: size, cell: cell)
        let next = place(spots, first: [moving])
        return next.count == spots.count ? next.map { $0.reindexed(placements[$0.index].index) } : nil
    }

    public var row: SpotSize {
        SpotSize(columns: columns, rows: 1)
    }

    public var windowWidth: CGFloat {
        width + 2 * SpotTokens.halo
    }

    public var height: CGFloat {
        SpotTokens.height(rows: rows)
    }

    public var width: CGFloat {
        SpotTokens.width(columns: columns)
    }

    private func holds(_ cell: PanelCell) -> Bool {
        cell.row < rows && cell.column < columns
    }

    private func clamped(_ cell: PanelCell, for size: SpotSize) -> PanelCell {
        PanelCell(
            row: min(max(cell.row, 0), max(rows - size.rows, 0)),
            column: min(max(cell.column, 0), max(columns - size.columns, 0))
        )
    }

    private func freeCell(for size: SpotSize, from start: Int, in taken: [Bool]) -> PanelCell? {
        (start..<taken.count).lazy
            .map { PanelCell(row: $0 / columns, column: $0 % columns) }
            .first { fits(size, at: $0, in: taken) }
    }

    private func fits(_ size: SpotSize, at cell: PanelCell, in taken: [Bool]) -> Bool {
        guard cell.row >= 0, cell.column >= 0, cell.row + size.rows <= rows, cell.column + size.columns <= columns else { return false }
        for row in cell.row..<(cell.row + size.rows) {
            for column in cell.column..<(cell.column + size.columns) where taken[row * columns + column] { return false }
        }
        return true
    }

    private func mark(_ cell: PanelCell, _ size: SpotSize, in taken: inout [Bool]) {
        for row in cell.row..<(cell.row + size.rows) {
            for column in cell.column..<(cell.column + size.columns) { taken[row * columns + column] = true }
        }
    }

    private func occupancy(of placements: [SpotPlacement]) -> [Bool] {
        var taken = Array(repeating: false, count: columns * rows)
        for placement in placements {
            let cell = clamped(PanelCell(row: placement.row, column: placement.column), for: placement.size)
            mark(cell, placement.size, in: &taken)
        }
        return taken
    }
}
