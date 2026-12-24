import Foundation

public struct SpotResize: Equatable, Sendable {
    public let index: Int
    public var choice: SizeChoice
    let panel: PanelLayout
    private let layouts: [SpotSize: [SpotPlacement]]

    public init(id: String, index: Int, placements: [SpotPlacement], choices: [SpotSize], panel: PanelLayout) {
        self.index = index
        let placement = placements.first { $0.index == index } ?? SpotPlacement(index: index, row: 0, column: 0, size: .small)
        self.panel = panel
        var layouts = [placement.size: placements]
        for size in choices where size != placement.size {
            guard let places = panel.moved(index, to: placement.cell, size: size, in: placements) else { continue }
            layouts[size] = places
        }
        self.layouts = layouts
        let rects = layouts.compactMapValues { $0.first { $0.index == index }?.rect }
        choice = SizeChoice(id: id, start: placement.size, rects: rects, order: choices)
    }

    public var id: String { choice.id }
    public var start: SpotSize { choice.start }
    public var choices: [SpotSize] { choice.choices }

    public var size: SpotSize {
        get { choice.size }
        set { choice.size = newValue }
    }

    var layout: [SpotPlacement] {
        layout(of: size)
    }

    public func layout(of size: SpotSize) -> [SpotPlacement] {
        layouts[size] ?? []
    }

    public func placement(of size: SpotSize) -> SpotPlacement? {
        layout(of: size).first { $0.index == index }
    }

    public func corner(movedBy translation: CGSize) -> CGPoint {
        choice.corner(movedBy: translation)
    }

    public func nearest(to point: CGPoint) -> SpotSize {
        choice.nearest(to: point)
    }
}
