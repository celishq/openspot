public struct OpenWork: Equatable, Sendable {
    public let name: String
    public let waits: Bool

    public init(name: String, waits: Bool = false) {
        self.name = name
        self.waits = waits
    }
}
