public struct SourcedMedia<Content> {
    private var loaded: (source: String, content: Content)?

    public init() {}

    public func content(of source: String) -> Content? {
        loaded.flatMap { $0.source == source ? $0.content : nil }
    }

    public mutating func take(_ content: Content?, of source: String) {
        loaded = content.map { (source, $0) }
    }
}
