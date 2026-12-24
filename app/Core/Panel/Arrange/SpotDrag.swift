import Foundation

public struct SpotDrag: Equatable, Sendable {
    public enum Origin: Equatable, Sendable {
        case panel
        case list
        case store
    }

    public let id: String
    public let origin: Origin
    public let index: Int
    public let home: PanelCell?
    public let start: SpotSize
    public private(set) var cell: PanelCell?
    public private(set) var layout: [SpotPlacement]
    public private(set) var placement: SpotPlacement?
    private let homeLayout: [SpotPlacement]
    let panel: PanelLayout
    private let choices: [SpotSize]

    public init(id: String, origin: Origin = .panel, index: Int, placements: [SpotPlacement], panel: PanelLayout, choices: [SpotSize]) {
        let placement = placements.at(index) ?? SpotPlacement(index: index, row: 0, column: 0, size: .small)
        self.init(id: id, origin: origin, placement: placement, size: placement.size, placements: placements, panel: panel, choices: choices)
    }

    public init(guest id: String, origin: Origin, size: SpotSize, placements: [SpotPlacement], panel: PanelLayout, choices: [SpotSize]) {
        self.init(id: id, origin: origin, placement: nil, size: size, placements: placements, panel: panel, choices: choices)
    }

    private init(id: String, origin: Origin, placement: SpotPlacement?, size: SpotSize, placements: [SpotPlacement], panel: PanelLayout, choices: [SpotSize]) {
        self.id = id
        self.origin = origin
        self.placement = placement
        index = placement?.index ?? (placements.map(\.index).max() ?? -1) + 1
        home = placement?.cell
        start = size
        cell = home
        layout = placements
        homeLayout = placements
        self.panel = panel
        self.choices = choices
    }

    var open: PanelLayout {
        panel.opened(around: homeLayout, for: start)
    }

    public var isGuest: Bool {
        home == nil
    }

    public var homeRect: CGRect {
        SpotPlacement(index: index, row: homeCell.row, column: homeCell.column, size: start).rect
    }

    public var homeCell: PanelCell {
        home ?? PanelCell(row: 0, column: 0)
    }

    public func cell(movedBy translation: CGSize) -> PanelCell {
        let rect = homeRect
        return open.cell(near: CGPoint(x: rect.minX + translation.width, y: rect.minY + translation.height), for: .small)
    }

    public func moved(to cell: PanelCell?) -> SpotDrag? {
        var next = self
        next.cell = cell ?? home
        guard let cell = next.cell, cell != home else {
            next.layout = homeLayout
            next.placement = homeLayout.at(index)
            return next
        }
        guard !isGuest else {
            let size = panel.size(of: start, at: cell, among: [], choices: choices)
            let room = panel.room(for: [PanelSpot(size: size, cell: cell)], among: homeLayout)
            guard room.others.count == homeLayout.count, let placement = room.guests.first else { return nil }
            next.layout = room.others
            next.placement = placement.reindexed(index)
            return next
        }
        let size = panel.size(of: start, at: cell, among: homeLayout.filter { $0.index != index }, choices: choices)
        guard let layout = panel.moved(index, to: cell, size: size, in: homeLayout) else { return nil }
        next.layout = layout
        next.placement = layout.at(index)
        return next
    }

    public func among(_ placements: [SpotPlacement]) -> SpotDrag? {
        SpotDrag(guest: id, origin: origin, size: start, placements: placements, panel: panel, choices: choices).moved(to: cell)
    }

    public func capped(_ translation: CGSize, within bounds: CGRect) -> CGSize {
        let rect = homeRect
        let x = min(max(translation.width, bounds.minX - rect.minX), bounds.maxX - rect.maxX)
        let y = min(max(translation.height, bounds.minY - rect.minY), bounds.maxY - rect.maxY)
        return CGSize(width: x, height: y)
    }

    public func holds(movedBy translation: CGSize) -> Bool {
        let rect = homeRect
        let centre = CGPoint(x: rect.midX + translation.width, y: rect.midY + translation.height)
        return CGRect(x: 0, y: 0, width: open.width, height: open.height).insetBy(dx: -SpotTokens.cell / 2, dy: -SpotTokens.cell / 2).contains(centre)
    }
}
