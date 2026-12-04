import Foundation

public struct SpotPin: Equatable, Sendable {
    public enum Target: Equatable, Sendable {
        case slot(PanelCell, SpotSize)
        case swap(String, PanelCell, SpotSize)

        public var cell: PanelCell {
            switch self {
            case .slot(let cell, _), .swap(_, let cell, _): cell
            }
        }

        public var size: SpotSize {
            switch self {
            case .slot(_, let size), .swap(_, _, let size): size
            }
        }
    }

    public let id: String
    public let start: CGPoint
    public let size: SpotSize
    public private(set) var target: Target?
    public private(set) var layout: [SpotPlacement]
    let panel: PanelLayout
    let placements: [SpotPlacement]
    private let ids: [String?]
    private let choices: [SpotSize]

    init(id: String, start: CGPoint, size: SpotSize, choices: [SpotSize], panel: PanelLayout, placements: [SpotPlacement], ids: [String?]) {
        self.id = id
        self.start = start
        self.size = size
        self.choices = choices
        self.panel = panel
        self.placements = placements
        self.ids = ids
        layout = placements
    }

    public var carriedSize: SpotSize {
        target?.size ?? size
    }

    public var landing: CGRect? {
        target.map { SpotPlacement(index: 0, row: $0.cell.row, column: $0.cell.column, size: $0.size).rect }
    }

    func moved(by translation: CGSize) -> SpotPin {
        var next = self
        let corner = CGPoint(x: start.x + translation.width, y: start.y + translation.height)
        let pushed = pushed(at: corner)
        next.target = pushed?.target ?? target(at: corner)
        next.layout = pushed?.layout ?? placements
        return next
    }

    private func pushed(at corner: CGPoint) -> (target: Target, layout: [SpotPlacement])? {
        guard let cell = cell(at: corner) else { return nil }
        let size = panel.size(of: size, at: cell, among: placements, choices: choices)
        let spots = placements.map { PanelSpot(size: $0.size, cell: $0.cell) } + [PanelSpot(size: size, cell: cell)]
        let laid = panel.place(spots, first: placements.count)
        guard laid.count == spots.count, let landed = laid.last else { return nil }
        return (.slot(landed.cell, landed.size), Array(laid.dropLast()))
    }

    private func cell(at corner: CGPoint) -> PanelCell? {
        let half = SpotTokens.cell / 2
        let centre = CGPoint(x: corner.x + half, y: corner.y + half)
        guard CGRect(x: 0, y: 0, width: panel.width, height: panel.height).insetBy(dx: -half, dy: -half).contains(centre) else { return nil }
        return panel.cell(near: corner, for: .small)
    }

    private func target(at corner: CGPoint) -> Target? {
        guard let cell = cell(at: corner) else { return nil }
        if let card = placements.first(where: { covers($0, cell) }) {
            guard ids.indices.contains(card.index), let leaving = ids[card.index] else { return nil }
            let others = placements.filter { $0.index != card.index }
            let size = choices.contains(card.size) ? card.size : panel.fit(size, at: card.cell, among: others, choices: choices) ?? card.size
            return .swap(leaving, card.cell, size)
        }
        return panel.fit(size, at: cell, among: placements, choices: choices).map { .slot(cell, $0) }
    }

    private func covers(_ placement: SpotPlacement, _ cell: PanelCell) -> Bool {
        (placement.row..<(placement.row + placement.size.rows)).contains(cell.row)
            && (placement.column..<(placement.column + placement.size.columns)).contains(cell.column)
    }
}
