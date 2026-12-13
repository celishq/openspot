import CoreGraphics

public struct BoxPlacements {
    private struct Proposal: Hashable {
        let width: CGFloat?
        let height: CGFloat?
    }

    private var kept: [Proposal: BoxLayout.Placement] = [:]

    public init() {}

    public mutating func placement(width: CGFloat?, height: CGFloat?, _ place: () -> BoxLayout.Placement) -> BoxLayout.Placement {
        let proposal = Proposal(width: width, height: height)
        if let placement = kept[proposal] { return placement }
        let placement = place()
        kept[proposal] = placement
        return placement
    }
}
