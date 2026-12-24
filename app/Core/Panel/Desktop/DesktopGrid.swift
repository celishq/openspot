import CoreGraphics

public struct DesktopGrid: Equatable, Sendable {
    private let area: CGRect
    private let layout: PanelLayout

    public init(area: CGRect) {
        self.area = area.insetBy(dx: SpotTokens.desktopMargin, dy: SpotTokens.desktopMargin)
        layout = PanelLayout(
            columns: Self.count(in: self.area.width, gap: SpotTokens.columnGap),
            rows: Self.count(in: self.area.height, gap: SpotTokens.rowGap)
        )
    }

    public func frames(of cards: [DesktopCard]) -> [String: CGRect] {
        let laid = layout.place(cards.map { PanelSpot(size: $0.size, cell: nil) })
        return Dictionary(laid.map { (cards[$0.index].id, $0.rect.offsetBy(dx: area.minX, dy: area.minY)) }, uniquingKeysWith: { first, _ in first })
    }

    private static func count(in length: CGFloat, gap: CGFloat) -> Int {
        max(Int((length + gap) / (SpotTokens.cell + gap)), 0)
    }
}
