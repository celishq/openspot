import Foundation

public struct WindowPast: Equatable, Sendable {
    private var gone: Set<UInt32> = []

    public init() {}

    public mutating func opened(_ id: UInt32, kind: WindowKind) {
        if kind == .other { gone.insert(id) } else { gone.remove(id) }
    }

    public mutating func closed(_ id: UInt32) {
        gone.insert(id)
    }

    public mutating func keep(only ids: Set<UInt32>) {
        gone.formIntersection(ids)
    }

    func holds(_ id: UInt32) -> Bool {
        gone.contains(id)
    }
}
