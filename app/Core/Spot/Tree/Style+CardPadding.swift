import CoreGraphics

extension Style {
    public static func cardPadding(for size: SpotSize) -> [Edge: Length] {
        let isSmall = size == .small
        let end = Length.points(isSmall ? SpotTokens.controlPadding : SpotTokens.padding)
        let side = isSmall ? end : .points(SpotTokens.padding + SpotTokens.glyphInset)
        return [.top: end, .bottom: end, .left: side, .right: side]
    }

    public func padded(by defaults: [Edge: Length]) -> Style {
        var next = self
        next.padding = defaults.merging(padding) { $1 }
        return next
    }
}
