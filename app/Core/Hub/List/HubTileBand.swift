public struct HubTileBand: Equatable, Sendable {
    public struct Step: Equatable, Sendable {
        public let entered: [String]
        public let left: [String]
    }

    public private(set) var ids: [String] = []

    public init() {}

    public mutating func take(_ next: [String]) -> Step? {
        guard next != ids else { return nil }
        let old = Set(ids)
        let new = Set(next)
        let step = Step(entered: next.filter { !old.contains($0) }, left: ids.filter { !new.contains($0) })
        ids = next
        return step
    }
}
