import CoreGraphics

public struct DesktopScreen: Equatable, Sendable {
    public let id: String
    public let area: CGRect

    public init(id: String, area: CGRect) {
        self.id = id
        self.area = area
    }

    var grid: CGRect {
        area.insetBy(dx: SpotTokens.desktopMargin, dy: SpotTokens.desktopMargin)
    }

    var layout: PanelLayout {
        PanelLayout(columns: Self.count(in: grid.width, gap: SpotTokens.columnGap), rows: Self.count(in: grid.height, gap: SpotTokens.rowGap))
    }

    private static func count(in length: CGFloat, gap: CGFloat) -> Int {
        max(Int((length + gap) / (SpotTokens.cell + gap)), 0)
    }

    func distance(to point: CGPoint) -> CGFloat {
        hypot(max(area.minX - point.x, 0, point.x - area.maxX), max(area.minY - point.y, 0, point.y - area.maxY))
    }
}
