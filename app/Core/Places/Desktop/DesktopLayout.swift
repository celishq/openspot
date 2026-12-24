import CoreGraphics

public struct DesktopLayout: Equatable, Sendable {
    public let frames: [String: CGRect]
    private let screens: [DesktopScreen]
    private let cards: [DesktopCard]
    private let cells: [String: DesktopPlace]

    public init(screens: [DesktopScreen], cards: [DesktopCard]) {
        self.screens = screens
        self.cards = cards
        var frames: [String: CGRect] = [:]
        var cells: [String: DesktopPlace] = [:]
        for screen in screens {
            let shown = cards.filter { Self.screen(of: $0, in: screens) == screen }
            let grid = screen.grid
            let spots = shown.map { card in PanelSpot(size: card.size, cell: card.place.flatMap { $0.display == screen.id ? $0.cell : nil }) }
            for placement in screen.layout.place(spots) {
                let id = shown[placement.index].id
                frames[id] = placement.rect.offsetBy(dx: grid.minX, dy: grid.minY)
                cells[id] = DesktopPlace(display: screen.id, cell: placement.cell)
            }
        }
        self.frames = frames
        self.cells = cells
    }

    private static func screen(of card: DesktopCard, in screens: [DesktopScreen]) -> DesktopScreen? {
        screens.first { $0.id == card.place?.display } ?? screens.first
    }

    public func moved(_ id: String, to frame: CGRect, size: SpotSize? = nil) -> [String: DesktopPlace]? {
        let centre = CGPoint(x: frame.midX, y: frame.midY)
        guard let held = cards.first(where: { $0.id == id }), let screen = screens.min(by: { $0.distance(to: centre) < $1.distance(to: centre) }) else { return nil }
        let card = DesktopCard(id: id, size: size ?? held.size, place: held.place, isInFront: held.isInFront)
        let layout = screen.layout
        guard layout.columns >= card.size.columns, layout.rows >= card.size.rows else { return nil }
        let grid = screen.grid
        let cell = layout.cell(near: CGPoint(x: frame.minX - grid.minX, y: frame.minY - grid.minY), for: card.size)
        let shown = cards.filter { $0.id != id && cells[$0.id]?.display == screen.id } + [card]
        let spots = shown.map { PanelSpot(size: $0.size, cell: $0.id == id ? cell : cells[$0.id]?.cell) }
        let laid = layout.place(spots, first: [spots.count - 1])
        guard laid.count == spots.count else { return nil }
        let kept = laid.filter { placement in
            let card = shown[placement.index]
            return card.id == id || card.place == nil || card.place?.display == screen.id
        }
        return Dictionary(uniqueKeysWithValues: kept.map { (shown[$0.index].id, DesktopPlace(display: screen.id, cell: $0.cell)) })
    }
}
