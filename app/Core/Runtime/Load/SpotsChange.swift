public struct SpotsChange: Equatable, Sendable {
    public let reloads: Bool
    public let spots: Set<String>

    public var isEmpty: Bool {
        !reloads && spots.isEmpty
    }
}
