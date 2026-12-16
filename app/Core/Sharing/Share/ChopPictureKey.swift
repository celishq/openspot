public struct ChopPictureKey: Hashable, Sendable {
    private let files: [String?]
    private let symbol: String
    private let normal: Chop?

    public init(_ chop: Chop, withNormal: Bool) {
        files = [chop.shape, chop.body, chop.art, chop.mask]
        symbol = chop.symbol
        normal = withNormal ? chop : nil
    }
}
