public struct ChopPictureKey: Hashable, Sendable {
    private let files: [ChopLayer: ChopFile]
    private let symbol: String
    private let normal: Chop?

    public init(_ chop: Chop, withNormal: Bool) {
        files = chop.files
        symbol = chop.symbol
        normal = withNormal ? chop : nil
    }
}
