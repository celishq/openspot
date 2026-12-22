import CoreGraphics

public struct KnownSizes: Equatable, Sendable {
    public var words: [String: CGFloat]
    public var list: CGFloat?

    public static let none = KnownSizes()

    public init(words: [String: CGFloat] = [:], list: CGFloat? = nil) {
        self.words = words
        self.list = list
    }
}
